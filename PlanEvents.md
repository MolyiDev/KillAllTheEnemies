# Events, modifiers and the upgrade pod (plan)

How a run stops feeling the same twice: the run upgrade picked from a pod that lands in the fight instead of a screen
that stops the match, a roulette of modifiers every 5 waves, a wheel for each boss, events with goals on the map,
shrines that trade risk for reward, rare drops from kills, and what makes each run different from its start. Planned
on 2026-12-08 from the user's brief and a study of other games (section 2). Nothing here is built yet.

## 1. The user's rules

- **The game never stops for an upgrade** (2026-12-06): the hand of three cards dealt every wave paused the match,
  every ability and ultimate with it, and cut the flow. Stopping every few waves instead is not wanted either.
- **A HUD strip of cards was tried and dropped** for the controller: a pick took two presses and a borrowed d-pad
  (mock-ups kept in `Assets/ui/upgradepick/preview/strip/`, story `tools/uimatt/UpgradeStrip.story.luau`).
- **The upgrade comes in a pod that lands on the map**, and a pick is one held prompt, the same on every device.
- **One pod for the whole party, each player sees their own cards.** It lands between the players, leaning toward
  where most of them stand.
- **The prompt is ours** (`PromptController` / `UI/WorldPrompt`, the lobby keeper's), never Roblox's.
- **The pod's shape is judged on the model**: a square pod (three cards and a reroll face) may look strange, so it is
  rendered before it is picked.
- **The game must feel different every run, and crazy**: a roulette of modifiers every 5 waves, boss twists (two
  bosses), chests with items, events with objectives that come now and then.

## 2. What other games do (the study)

- **Big rewards come from risks a player chooses.** Risk of Rain 2's shrines: the Shrine of the Mountain adds a boss
  to the level for more items, the Shrine of Chance takes Gold for a maybe, the Shrine of Blood trades health for
  Gold. Path of Exile: a Breach is touched to open a growing circle of monsters on a timer, a Ritual altar raises what
  was killed inside its ring to fight again. Hades' Erebus gates: a room that pays double if no damage is taken.
- **Good comes paired with bad.** Deep Rock Galactic puts up to two Warnings (harder, they pay more) and one Anomaly
  (good or odd) on a mission; Vermintide 2's Chaos Wastes pair a boon with a curse for a whole expedition; Helldivers 2
  stacks more modifiers on harder difficulties.
- **Silly rules bring players back.** Killing Floor 2's Weekly Outbreaks: monsters shrink when shot, swell like
  balloons, explode on death, big heads. Risk of Rain 2's Artifacts: Swarms (twice the monsters, half their health),
  Honor (every monster an elite), Kin (one monster type a level).
- **A thing that runs away is chased.** Diablo's treasure goblin runs and escapes through a portal if it is too slow
  to kill; players drop everything for it.
- **Rare drops from kills.** Call of Duty Zombies' power-ups: Insta-Kill, Double Points, Max Ammo, Nuke, Fire Sale,
  Carpenter, blinking on the floor for a few seconds.
- **Random swarms.** Vampire Survivors' random events: swarms that sweep across the screen, walls of flowers that
  close in round the player.
- **Pacing.** Left 4 Dead's director cycles build-up, peak and relax: an event lands in a quiet stretch or is the
  peak itself, never on top of another peak.

## 3. The upgrade pod

- **When:** as today's hand is dealt (each wave's kills done), never while a boss is coming or up (held for after its
  fall, as `UpgradesService` holds a hand today).
- **Where:** the plain average of the standing players' positions, which leans toward the bigger group by itself
  (three on the right and one on the left lands three quarters of the way right), snapped to the nearest floor
  monsters can reach too (Maps.md's rule), never inside a wall or on a player, with a floor warning before it lands
  (`floorWarning`, as an enemy's blow).
- **How it lands:** falls from the sky in a second or two and hits hard (`brokenFloor`), shoving the monsters round
  it back a little, so the picker gets room. Not a parachute: about 8 seconds is long in a wave.
- **What it shows:** each player's own three cards, one a face; another player's pod faces look shut to them. A
  player with a hand owed and another earned meanwhile sees x2 and picks twice from the same pod.
- **How it is picked:** walk to a face and hold the prompt. The prompt's key is to be picked: Roblox's default (E on a
  keyboard, X on a pad) is an ability on both, so F on a keyboard, and on a pad L3 or holding X with the ability held
  back while at the pod.
- **The reroll:** a fourth face with a die and REROLL $50 (a square pod: walk round to choose, the reroll is the same
  gesture, the three faces spin as a slot machine), or a small die stand beside a three-sided pod with its own prompt.
  Picked from the rendered model.
- **The timer: a hot pick.** Opened in its first ~10 seconds, every card is one rarity higher; after that a plain
  pick; when its timer runs out it picks one of the player's cards for them. Rushing into the crowd for the hot pick
  is the gamble; a whole upgrade is never lost to a timer.
- **What goes:** the pause, the untouchable picker (`Tags.Picking`), the countdown held for a pick, the 12 s auto
  pick, the pick screen (`UpgradePickController`'s cards in the world are kept as the pod's faces where they fit).

## 4. The roulette, every 5 waves

A wheel spins on the HUD after waves 5, 10 and 15. Each slot is **one curse and one blessing** for the next 5 waves; a
harder pair pays more Gems.

**Curses on the monsters**
- **Speed Demons:** 30% faster.
- **Splitters:** big ones split into two small ones as they die.
- **Elite Parade:** one in five is an elite.
- **Hunters:** they go for whoever is alone.
- **One Kind:** one monster type only, and lots of it.
- **Thick Skin:** the first blow on each is shrugged off.

**Curses on the map**
- **Fog:** you cannot see far; kills in the fog pay more.
- **Night:** the map goes dark and the monsters' eyes glow.
- **Thunderstorm:** lightning strikes warned spots, hurting monsters and players.
- **Hot Floor:** warned patches of the floor burn now and then.

**Blessings**
- **Gold Rush:** double Gold.
- **Chain Reaction:** every kill bursts and hurts the monsters round it.
- **Ricochet:** bullets bounce once.
- **Low Gravity:** everyone jumps high and killed bodies fly far.
- **Vampire:** every kill heals a little.
- **Cooldown Party:** abilities recharge twice as fast.
- **Ult Rain:** the ultimate's meter fills twice as fast.

**Just silly**
- **Balloon Monsters:** shot monsters swell and pop.
- **Tiny Terror:** monsters shrink as they are shot.
- **Giant Mode:** monsters bigger and slower.

## 5. The boss wheel, every 15th wave

- **Twin Bosses:** two at once, each with about 60% of its health.
- **Enraged:** faster and bigger, pays double.
- **Bodyguards:** the boss comes with an elite pack.
- **Golden Boss:** every hit spills Gold.
- **Shielded:** shield towers to destroy before it can be hurt (Deep Rock's Omen tower).
- **Giant:** 1.5 times the size and health, slower.

## 6. Events on the map

One every 2 or 3 waves, never the same twice in a row, each with a banner, a marker and a plain goal.

1. **Supply Crate** (the user's chest): falls on a parachute; a hold opens it. Inside, an item: Heal All, Nuke, a free
   turret, a gun for the run, a trick for the run.
2. **Thief:** a monster with a loot sack runs across the map dropping Gold as it is hit; killed before it reaches its
   hole, it bursts into a jackpot.
3. **Nest:** an egg nest grows somewhere; destroyed within 30 seconds or it hatches a wave (the EggSac enemy).
4. **Rift:** touched, it opens a growing circle pouring monsters for 20 seconds; every kill fills the reward.
5. **Altar:** kills inside its ring charge it; it pays the fuller it is.
6. **Hold the Zone:** stand in a ring 25 seconds while the crowd presses in.
7. **Meteor:** a growing shadow, the crash in 20 seconds: get out from under it. Its crater is mined for Gems
   (`brokenFloor`).
8. **Rescue:** a survivor in a cage; break it and walk them to the aircraft for a Gems bonus.
9. **Bounty:** an elite with a crown; whoever kills it gets a prize.
10. **Golden Monster:** one in the crowd turns gold and runs; killed, a jackpot.
11. **Stampede:** a wall of monsters charges across the map in a line: dodge it or mow it down.
12. **Encircle:** a ring of tough monsters closes in round the team.
13. **Kill Quota:** 100 kills in 30 seconds for a chest.
14. **Cursed Totem:** the monsters near it are stronger until it is destroyed.
15. **Merchant:** between waves, one rare thing for Gold.
16. **Mystery Box:** Gold rolls a special weapon for 3 waves, which shows the bundles' and paid weapons in a real fight.

## 7. Shrines (a player chooses the risk)

- **Shrine of Chance:** Gold for maybe a good item.
- **Blood Shrine:** health for Gold.
- **Challenge Shrine:** an elite pack now, and this wave pays double.
- **Perfect Shrine:** no damage taken this wave for a big prize.

## 8. Kill drops

Rare, blinking on the floor, gone in 10 seconds: **Double Gold**, **Insta-Kill**, **Freeze** (every monster stops for
3 seconds), **Magnet** (every coin flies in), **Full Cooldowns**, **Ult Charge**, **Half-Price** upgrades.

## 9. Each run different from its start

- **The run's own modifier**, shown on the lobby pad before the teleport (Deep Rock's mission modifiers).
- **A random boss order and monster mix** each run.
- **Weather and time of day** a run.
- **A weekly mode** set through the live configs (`MainConfig.json`, an `EConfigKeys` key), with bonus Gems.
- **A daily seeded run**: everybody plays the same run, ranked on the leaderboards the lobby already has.

## 10. Rules that keep it fair and buildable

- **The 255 cap holds**: monsters an event adds come out of the wave's budget; twin bosses fit.
- **One event at a time**, and never during a boss's intro or an execution.
- **Every danger is warned on the floor**, as an enemy's blow is (`TelegraphCore`, `floorWarning`).
- **Everything works on a phone**: events are prompts and walking, never a new button (the mobile controls rule).
- **Pacing**: events and pods go in the quiet stretch of a wave, or are its peak, never on top of another.

## 11. Order of work

First batch, enough for two runs to feel different:

1. The pod (section 3): its model rendered first (three-sided and square), then the landing, the faces and the prompt.
2. The 5-wave roulette with about 12 pairs (section 4), its wheel mocked up in rur first.
3. The boss wheel's Twin, Enraged and Golden (section 5).
4. The Thief, the Supply Crate and the Meteor (section 6), and the kill drops (section 8).

Then the rest of section 6, the shrines, and section 9.

## Sources

- Risk of Rain 2: [shrines](https://riskofrain2.wiki.gg/wiki/Shrines),
  [Shrine of the Mountain](https://riskofrain2.wiki.gg/wiki/Shrine_of_the_Mountain),
  [Shrine of Chance](https://riskofrain2.wiki.gg/wiki/Shrine_of_Chance),
  [artifacts](https://primagames.com/gaming/risk-of-rain-2-artifacts-guide-locations-codes-and-effects)
- Deep Rock Galactic: [mutators](https://gamepressure.com/deep-rock-galactic/mutators/z0d4c5),
  [machine events](https://deeprockgalactic.wiki.gg/wiki/Machine_Events)
- [Call of Duty Zombies power-ups](https://callofduty.fandom.com/wiki/Power-Ups)
- Killing Floor 2: [Weekly Outbreaks](https://www.invenglobal.com/articles/2186/explore-the-wild-and-wacky-new-game-modes-in-killing-floor-2-summer-sideshows-weekly-outbreak),
  [Boom](https://www.pcgamer.com/au/everythings-exploding-in-killing-floor-2),
  [Tiny Terror](https://pcgamer.com/killing-floor-2-tiny-terror)
- Path of Exile: [league mechanics](https://www.poewiki.net/wiki/League_mechanic),
  [PoE2 Breach and Ritual](https://www.pcgamer.com/games/rpg/path-of-exile-2-dawn-of-the-hunt-endgame)
- [Helldivers 2 operation modifiers](https://helldivers.wiki.gg/wiki/Operation_Modifiers)
- [Vermintide 2 Chaos Wastes](https://techraptor.net/gaming/guides/warhammer-vermintide-2-chaos-wastes-beginners-guide)
- [Vampire Survivors random events](https://gamerjournalist.com/all-randomize-minute-events-in-vampire-survivors-can-you-choose-your-own-events-modifiers/)
- Hades: [Erebus gates](https://primagames.com/gaming/hades-guide-infernal-gates-erebus),
  [chambers](https://hades.fandom.com/wiki/Chambers_and_Encounters)
- Left 4 Dead: [director scripts](https://developer.valvesoftware.com/wiki/Left_4_Dead_2/Scripting/Director_Scripts),
  [Mike Booth's slides](https://cdn.fastly.steamstatic.com/apps/valve/2009/ai_systems_of_l4d_mike_booth.pdf)
- [Diablo's treasure goblins](https://www.pcgamer.com/crushing-diablo-3s-treasure-goblins)
