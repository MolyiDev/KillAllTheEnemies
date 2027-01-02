# Weapons (plan)

The special weapons above each tier's plain guns: what each one is, its model, and the rules for choosing and placing
the next. Most are built: their numbers are in `Data/Weapons/<File>.luau` and Balance.md section 3 (each gun's score
and boss figure), their wiring in Architecture.md's WeaponService entry, their looks in the Models.md, VFX.md, Animations.md
and Viewmodel.md sections named in their rows, their sounds in Sounds.md. Balance.md is the method for the numbers;
this file is what to make and why.

The models were picked by the user from renders of the downloaded packs (`~/Downloads/models`):
`Assets/models/GunSources/candidates/preview/` (`tier1.png` to `tier4.png`, `more.png` section 5's ideas, `books.png`
every grimoire; `render.py` draws them again). Most specials ended up ours, built in the BlockyGunz kit with a pack
model as reference (Models.md sections 18 and 21).

**The rules for choosing and placing a weapon** (the user's calls, still binding):

- **A new look on a way of killing already in is not a new weapon** (2026-12-03): the Firework Launcher was turned
  down as the Rocket Launcher in other colours. No two weapons kill the same way (section 2).
- **A weapon goes in the tier its kind belongs to** (2026-12-06): tier 1 pistols and things thrown from the hand,
  tier 2 shotguns and SMGs, tier 3 rifles, tier 4 heavy. It must read as an upgrade on the weapons below it there: the
  Flare Gun, built as tier 3's Epic, read as a downgrade after the Grenade Launcher and went to tier 1 ("look at the
  big picture ... it's good for the tier 1"). Move a weapon, never retune it inside the wrong tier.
- **A free twin is a step below the weapon the bundle keeps** (2026-12-06): every bundle's weapon has a Gems weapon of
  its tier and rarity, plainer and never the better buy; a twin is a plain trick on pieces already built, never a
  showpiece (the Saw Launcher, the Shrink Ray and the Shark Launcher, offered as twins, were "even better than the
  paid one"). Today: the Fireball for the Potion Flask, the Dice Cup for the Frog Launcher, the Eye Book for tier 4's
  bundle Mythics (PlanEquipment.md section 7).
- **A bundle's weapon is the only way to get it** (`TGun.Bundle`: never sold for Gems, never featured).
- **One tier a class rarity** (2026-12-08): each class bundle's weapon is its tier's Mythic, the classes climbing with
  the tiers: the Witch (Uncommon) tier 1 (the Potion Flask), the Mandrake (Rare)
  tier 2 (the Frog Launcher), the Gargoyle (Epic) tier 3 (the Boulder), the Minotaur (Legendary) and the Lich (Mythic)
  tier 4 (the Double Axe, the Skull Staff). A weapon fits its class's theme: a rifle for the Gargoyle was turned down
  ("not really going with the theme"); it throws big rocks. **Two weapons may share a shape across tiers** when the
  element differs (the Boulder and the Fireball, both a ball over the palm: "a different tier and a different
  element").

## 1. Rarity is by tier

A gun's rarity says how special it is **inside its tier**, not among every gun in the game (the user, 2026-11-30:
"they are uncommon in their tier"). Every tier reads the same:

| Rarity | In every tier |
| --- | --- |
| Common | the free starter |
| Uncommon | the plain paid guns |
| Rare, Epic, Legendary, Mythic | the special weapons below, each killing in its own way |

The rarity is also the model's folder (`Assets/models/Guns/<Rarity>/`, Balance.md section 2). One exception: the
SCAR is Rare with no trick of its own (the user: "make the scar a rare weapon, don't care if it doesn't have something
special"), kept Rare for being the free rewards' prize (`TGun.IsFreeReward`). The shop's rotating featured gun was
taken out on 2026-12-05.

## 2. Limits to design inside

- **The ladder caps power in tiers 1 to 3.** Every step of a run must be a step up (Balance.md section 1), so even a
  Mythic pistol loses to the Double Barrel. Only tier 4 has no gun above it; its cap is that a boss fight never drops
  to about a minute (Balance.md section 9, step 4).
- **The room between a tier's best Uncommon and the next starter is narrow** (scores of 2026-11-29: tier 1 x1.77,
  tier 2 x1.16, tier 3 x1.09). As built, each special scores inside that band, in price order (Balance.md section 3):
  rarity buys a new way to kill and a look, not much more score, each special strongest where its mechanic shines (a
  crowd, a line, a boss). The other ways out, not taken: raise the next tier's starters (a whole-run rebalance,
  Balance.md section 9) or fewer specials in tiers 2 and 3.
- **How long a tier is held**: tier 1 waves 1 to 3 (under a minute of shooting), tier 2 4 to 9, tier 3 10 to 16 (the
  first boss), tier 4 17 to the end (Balance.md section 9). A tier 1 special is a minute's show, so its Gems stay low;
  the big showpieces earn their price in tiers 3 and 4.
- **Distinct mechanics.** No two weapons kill the same way. Section 5 marks the ideas that clash with one on the roster.
- **Melee always sends something out** (a slash, a ring, a pull). The crowd fills the screen and a boss's warnings
  punish standing close: a hammer that only hits what is in reach is a trap.
- **No weapon holds a body still: it may move one (a shove, a gather, a launch) or slow it for a moment** (the user,
  2026-11-30, building the Eye Book: "having a weapon that has crowd control is too strong"). Damage is balanced by the
  bodies' health growing with the waves; a hold works the same at every wave, and making bodies immune to it later
  would make the weapon pointless. The Double Barrel's `Knockback` is the measure: it moves bodies on every shot and
  they keep coming. A weapon's one rare big move may hold (the Eye Book's full hole), on a cooldown, and a body it held
  cannot be held again for a few seconds, so a party cannot chain it.
- **The trick shows on every shot.** Each special kills its own way on every shot, swing or kill; a plain gun with a
  move every few seconds feels less special than the guns below it. A Mythic may add a big move on top (every Nth
  shot, its charge shown on the model).
- **One button.** A phone has one fire button, held or locked for auto-fire, and no room for a second (the mobile
  controls rule). So no hold to charge and no right-click move: a player holds to keep shooting, not for a better
  shot. A weapon's big move comes on its own (every Nth shot, or a cooldown that throws it as the next shot). Two
  allowed shapes since: a shot that charges by itself before it fires (the Freeze Ray, `TGun.Charge`: its rate is
  still one a `FireInterval`), and a timed press that a held trigger never gets but never loses to (the Boulder).
- **Names are plain words a kid reads at a glance** (CLAUDE.md, Data): Spatula, Ice Hammer, Fireball.

## 3. The roster

"Built" rows point at their sections; each row keeps what it must do and the user's calls on it. Numbers: the data
file and Balance.md section 3.

### Tier 1 (pistols, waves 1-3)

| Rarity | Name | What it does, and the user's calls | Model and status |
| --- | --- | --- | --- |
| Rare | **Twin Pistols** (in the Multi Pistol's place since 2027-01-01, the user's word; whoever had it has these: save version 8) | a pistol in each hand, fired by turns: "The pairs" below | `GunRemakes/TwinPistols` (Models.md 150). In the code, on |
| Epic | **Fireball** | a ball of fire held in the open palm, pushed out like a cast: it flies straight and bursts on the first body, throwing what it kills out burning, and a new one grows in the palm. The Potion Flask's Gems twin: a burst, no puddle | ours, a cut cube of fire, its flames twirling (`GunSources/Fireball`, Models.md 30; it was the Fire Book). Built: `Spell` "Fireball", Hold "Cast" (VFX.md 56, Viewmodel.md 13) |
| Epic | **Flare Gun** (free for Roblox Plus members) | a big glowing flare that sticks in the body it hits and sets it burning, and the fire travels: it catches bodies pressed against a burning one and leaps on when a burning one dies, always the same fire with the time it has left. Not the Fireball's burst, the Hand Crossbow's stuck bolts (they blow), the Lightning Staff's chain (instant jumps) or a Flamethrower's cone. **Plus** (after Survive a Million Monkeys' Snowmaker): never sold for Gems; a Plus member claims it free and keeps it for good (decided here; the user may want it only while a member), everybody else sees GET PLUS (UI.md, "The offer card"; membership is `Player.HasRobloxSubscription`) | ours, a short fat flare pistol (`GunSources/FlareGun`, Models.md 56). Built: `TGun.Marks` Burn with `Catch` and `Spread` (VFX.md 75, Animations.md 43, Viewmodel.md 23). The range deals the flare's hit only (no burn). **Open**: a lobby stand with a VIEW prompt |
| Mythic | **Slime Blaster** (the Slime bundle's; picked by the user 2026-12-31) | the fat little slime in the gun's cup spits a blob with its whole face, over the crowd onto the body aimed at, where it sticks: each one makes it swell (three sizes, drawn on it, never written to the monster), the third makes it tremble and **pop**, hurting those round it and throwing a blob onto the nearest six, who swell and pop in turn, each in its own moment. **You feed one you choose**: the aim stays on the one being fed, and goes on from one that is full. One killed with a blob on it pops where it fell. A boss takes eight, which go together. The chain is held in: each pop is 0.72 of the one before, five deep, 22 a chain, 0.07 s apart. Left alone the slime turns round to look at its holder, and a chain of four or more delights it | ours (`GunSources/SlimeBlaster`, its HANDOFF.md). Built 2026-12-31: `TGun.Spell` "Blob" on `SlimeBlasterCore` (one rule for the match, the range and the balance tools), `SlimeBlasterController`, VFX.md 150. Sounds to come (`cues_slimeblaster.md`); its bundle is not on sale. Its free twin has to be plainer |
| Mythic | **Potion Flask** (the Witch bundle's; was the Poison Flask, tier 3 Epic, until 2026-12-08/09) | each throw is one of five potions from a shuffled bag (poison, frost, fire, shock, curse), each laying its debuff from its break and its puddle; every 8th the big potion. The flask in the hand is always the next throw's potion. **Each potion is its own damage kind** (the user, 2026-12-09: `FlaskCore.KINDS`), so a piece favouring a kind boosts that potion's throws only. **On the weapons screen it is a rainbow** (the user: "multicolor with all the colors it has"): `BodyMix`, the five potions in bands; the armoury shows each in turn. A body in two puddles takes one puddle's damage. Its toss is flatter and quicker than the Grenade Launcher's lob. Moving to tier 1 had to shrink the puddle, not only the damage | ours, a round-bellied flask (`GunSources/PoisonFlask`, Models.md 27 "Five potions, one mesh"). Built: `Spell` "Flask", Hold "Throw" (VFX.md 53). **Open**: `ReadyBig` and `BreakBig` sounds; Potion Toss and the Throw hold both throw from the Witch's hands: check they come from different hands |
| Legendary | **Hand Crossbow** | a self-loading pistol crossbow: each bolt sticks in what it hits, and a moment after the first bolt went into a body every bolt in it (up to four) blows as one, wider for each. Hold on one body for a big blast or spread the bolts. The fuse beats faster and its reach is drawn on the floor on each beat; a body killed meanwhile drops its bolts, which still blow | ours, from the user's three pictures (`GunSources/HandCrossbow`, Models.md 35). Built: `TGun.Stick` on `CrossbowCore` (VFX.md 61, Animations.md 28, Viewmodel.md 19) |
| Mythic | **Spatula** | swung forehand and backhand: each smack meets the nearest body in front, its gold wave out to its reach, and a body it kills is batted off low and fast, bowling over the bodies it flies through. Every 8th swing is the flip: a giant gold ghost spatula scoops the nearest few and throws them high. Its slots fill with light as the flip charges; an arc on the floor shows where its damage stops | ours, a gold grill turner (`GunSources/Spatula`, Models.md 26; Tugkandeman `the_spatula` its reference). Built: `Spell` "Smack", Hold "Melee", kills through `launches` (VFX.md 52) |

### Tier 2 (shotguns and SMGs, waves 4-9)

| Rarity | Name | What it does, and the user's calls | Model and status |
| --- | --- | --- | --- |
| Rare | **Auto Shotgun** | a shotgun that fires as fast as you click: the Pump Shotgun's pellets three times a second | ours, magazine-fed on the AK's pattern (`GunSources/AutoShotgun`, Models.md 25). Built (VFX.md 49) |
| Epic | **Whip** | a long thin crack down the aim, hardest at the tip, where a spark pops so the sweet spot shows: it rewards keeping your distance, the Spatula's opposite. The lash reaches to where you aim and stings what it crosses | ours, a bullwhip carried coiled, the lash one skinned mesh (`GunSources/Whip`, Models.md 34). Built: `Spell` "Crack", its own Hold "Whip" (a Poser is one a hold) (VFX.md 60, Animations.md 27, Viewmodel.md 18) |
| Legendary | **Boombox** | every shot is one beat: a ring of sound pulses out around you, no aim, and the bodies it catches bob and slow for a moment (a slow, never a hold). Every 4th beat is the bass drop, bigger and harder. Carried on the shoulder, cones pumping. Around you and a slow, where the Electric Guitar is aimed and shoves; the two music weapons sit in different tiers | ours, a cassette boombox with a skull radiator on each end (`GunSources/Boombox`, Models.md 32). Built: `Spell` "Beat", Hold "Shoulder" (VFX.md 57, Animations.md 24, Viewmodel.md 15) |
| Mythic | **Dice Cup** | each shot shakes the cup and slams it forward: two big dice tumble into the crowd, hitting what they roll through, and each blows by its face where it stops (a 1 pops, a 6 booms); doubles fuse into one giant gold die. **A cup, not a die in the hand**: a bare throw felt lame (the user, 2026-12-03), so the shake and the numbers coming up are the show. A 1 must still feel fine. Lucky throws, mega throws and jackpots build on the cup. The Frog Launcher's Gems twin | ours, a black leather cup, gold rim, red felt (`GunSources/DiceCup`, Models.md 31). Built: `Spell` "Dice" on `DiceCore` (VFX.md 58, Animations.md 25, Viewmodel.md 16) |
| Mythic | **Frog Launcher** (the Mandrake bundle's) | a fat bog toad sits in a hollow log launcher. Every shot it leaps onto the body the smart aim picks, squashes it and splashes bog water round, then **hops on** (each hop a short arc seen travelling) onto bodies it has not landed on, further from its shooter, four landings, then plops into the floor. Every 6th shot is the giant bullfrog, harder, throwing what it kills high. Scored level with its twin the Dice Cup (its edge is the show). Not the Lightning Staff's chain (no flight), the Skull Staff's skulls (homing bites), the dice (rolled on the floor) or the Grenade Launcher's bounce: it lands on bodies from above, always deeper into the crowd | ours, a mossy log with a toadstool ram, its charge five little toadstools; the flying toad its own model (`GunSources/FrogLauncher`, `LeapFrog`, Models.md 74). Built: `Spell` "Frog", the hops planned by the server (`FrogCore.Plan`) (VFX.md 83, Animations.md 51). Not yet seen by the user |

### Tier 3 (rifles, waves 10-16, the first boss)

| Rarity | Name | What it does, and the user's calls | Model and status |
| --- | --- | --- | --- |
| Rare | **Grenade Launcher** | grenades lobbed in an arc onto the aim: a body stops one and it blows, anything else bounces it once | ours, a six-shot drum launcher (`GunSources/GrenadeLauncher`, Models.md 24). Built: `TGun.Lob` (VFX.md 48) |
| Rare | **SCAR** | plain; the free rewards' prize (section 1) | the pack's |
| Epic | **Freeze Ray** (picked 2026-12-06 as the flask's free twin; the tier's one Epic since the flask left) | a chunky ray rifle: each shot charges, then booms a thick ray of frost through everything on its line, chilling it. A body slows as the chill builds (a slow, never a hold), chilled through it takes more from every blow, and one killed then shatters into ice that hits its neighbours. The user on its first looks: "it's more like freeze projectiles", then "too much firerate to be a ray ... it loads up the ray like for 0.6s or more and then BOOM and it's more thicker". As a flying shot that stopped in its first body it scored too low: every tier 3 rifle pierces | ours (Models.md 65). Built: `TGun.Marks` Chill, Pierce, `TGun.Charge`, Hold "Rifle", drawn by `freezeFx` (VFX.md 79, Viewmodel.md 24) |
| Legendary | **Lightning Staff** | every bolt jumps on to more bodies near the one it hits, and every 6th cast calls a thunder strike down where the bolt stopped (the reference pack's own move); held upright, its charge a cube of light growing among its crystals | ours, the SamusDev `awakened_mage_runestaff` remade in the kit (`GunSources/LightningStaff`, Models.md 28). Built: `TGun.Chain`, `TGun.Strike`, Hold "Staff" (VFX.md 54, Animations.md 23, Viewmodel.md 12) |
| Mythic | **Electric Guitar** | every strum sends a crackling wave in a cone down the aim that hits everything in it and shoves it back. Every 8th strum is the pyro: **an arc of fire, not a line** (the user's, 2026-12-03), jets bursting up row by row across the cone. Electric in look only: it does not chain (the Lightning Staff's). Slung across the body, both arms on it | ours, a black metal star guitar (`GunSources/ElectricGuitar`, Models.md 33). Built: `Spell` "Strum", Hold "Guitar" (VFX.md 59, Animations.md 26, Viewmodel.md 17) |
| Mythic | **Boulder** (the Gargoyle bundle's; the user's design, 2026-12-07) | earth control: a rock forms out of stones torn from the floor and floats over the open hand, then is thrown down the aim. **Every throw is bigger than the last** up to the 8th, a boulder, then it starts again; a bigger rock ploughs through more bodies before it bursts into little rocks. **A timed press** forms it faster and bigger. See "The Boulder: what to build" | ours (`GunSources/Boulder`, Models.md 67). Built: `Spell` "Boulder" on `BoulderCore`, Hold "Cast" (VFX.md 81, Animations.md 48, Viewmodel.md 26) |

### Tier 4 (heavy, wave 17 to the end, two bosses)

| Rarity | Name | What it does, and the user's calls | Model and status |
| --- | --- | --- | --- |
| Rare | **Rocket Launcher** | rockets you watch fly that burst in a wide blast, throwing what they kill out and shoving the rest. The daily rewards' week 1 day 7 and no other way (`TGun.IsDailyPrize`) | ours, an RPG-7 (`GunSources/RocketLauncher`, Models.md 23). Built (VFX.md 47) |
| Epic | **Harpoon Gun** (the Arsenal Bundle's, and on Gems) | a heavy harpoon goes through every body on its line and carries the pile to the first wall or the end of its reach, where it slams it down, harder the more bodies are on it. They keep coming after the drop (a move, never a hold). **One harpoon out at a time**: the next waits until it is home. Section 5's Spear Gun made a tier 4 gun | ours, a fat barrel through a reel of red line (`GunSources/HarpoonGun`, Models.md 55). Built: `Spell` "Harpoon", Hold "Rifle" (VFX.md 73, Animations.md 41, Viewmodel.md 21) |
| Epic | **Ice Hammer** (picked 2026-11-30; not built) | the slam sends out a ring of frost: bodies in it freeze over and shatter on the next hit; frozen, a body still creeps on or thaws in about a second (no hold). Moved from tier 2 ("two hammers in one tier is strange"). **Open**: since the Freeze Ray chills and shatters, it takes another trick or goes back to section 5, and whether it stands beside the Harpoon Gun as a second Epic | `ice_hammer` (Tugkandeman). Needs the slam ring (section 4) |
| Legendary | **Laser Cannon** | a beam that stays on while the button is held: every body on its line burns while the beam touches it, so it is swept across the crowd. No charge (one button). It took the Doom Cannon's place, whose hold to charge broke the one button and whose licence is unconfirmed | ours, a shoulder cannon (`GunSources/LaserCannon`, Models.md 29). Built: `TGun.IsBeam`, `PierceKeep`, Hold "Cannon" (VFX.md 55) |
| Mythic | **Double Axe** (the Minotaur bundle's) | see Balance.md section 3 ("The Double Axe nerfed") and VFX.md 64, 68; its slam's crack line and blades of light are liked and stay | ours (`GunSources/DoubleAxe`). Built |
| Mythic | **Eye Book** (on Gems: the free tier 4 Mythic) | every shot is a small eye: where it lands it gathers the bodies within a few studs onto its point for a moment, then bursts (they keep coming, bunched). Every eighth shot, or on a cooldown, the eye opens all the way: a black hole thrown as the next shot drags the crowd in, collapses and bursts; a body it pulled cannot be pulled again for a few seconds. The charge's growing cube is the cooldown shown on the book | `magicbook1` / `magicbook1opened`. Built: `Spell` "Eye" |
| Mythic | **Skull Staff** (the Lich bundle's) | a staff topped with a horned skull, carried upright. **Every cast** its jaw snaps open and flaming skulls burst out in a fan, each flying after a body near the aim (seen travelling and steering, never a jump), biting through it and turning on the nearest it has not bitten. **Every 6th cast is the Death's Head**: a giant skull flies slowly down the aim, chomping what it closes on and swallowing what it kills, and bursts into a swarm of small skulls where it stops. Its charge is the spine's discs, lit from the lowest up (read from behind, where its holder is). **At the Double Axe's level** (the user: "a powerful beast"). Arcane. Not the Lightning Staff's chain, the Eye Book's gather, the Laser Cannon's line, or bodies bursting where they die (Corpse Lance's) | ours, a horned block skull caging a turning crystal (`GunSources/SkullStaff`, Models.md 54, its flying skulls 58); 9 studs, planted by its foot so it all but stands on the floor in the hand (the user's). Built: `Spell` "Skulls", its own Hold "Skull" (the Lightning Staff's jab tipped the wrong side at the crowd) (VFX.md 74, Animations.md 42, Viewmodel.md 22). See "The Skull Staff: what to build" |
| Mythic | **Shark Launcher** (the store's exclusive: its own pass, 799 R$ with Gems, UI.md the Shark Launcher's card) | punches a whole shark out over its ramp: a little up, growing as it flies (a far shot builds a bigger, harder-biting shark: the user's technique), biting through what it flies through, then as its push runs out it bends down in **one smooth arc** and dives nose first into the ground where its bite does most, a shockwave tossing the survivors, and is gone under the ground. Every 6th shot is the giant black shark. The user's calls, each a build sent back: "it loses the shark element ... it goes out of the gun mostly in a horizontal push, and it looks pretty strange if it goes up or down in a snap" (a swim under the floor); "it just floats there ... when it has no more 'power' it does a smoothly arc (without being a snap) to the ground and goes under". The look: a whole shark launched, never a head on a tube, massive on the shoulder, its tail where the owner's camera sees it ("the shark should be big so the gun should be bigger with it"). The top of tier 4 | ours, the war shark in a water channel with a ram behind it (`GunSources/SharkLauncher`, Models.md 66; concepts `concepts/CONCEPTS.md`). Built: `Spell` "Shark" on `SharkCore` |
| Mythic | **Dragon Claw** (the Dragon bundle's; picked by the user 2026-12-31) | a scaled claw worn on each hand (a pair since 2026-12-31, the user's), fire alight between their scales. **Every swipe** flies on as one wide bent claw of three edges through the whole crowd (15 to 20 studs wide, 34 out; from above narrow, 42 out): each body once, a boss by all three edges. **Every 6th**, both rake across each other and cut a burning X that flies out and cuts too, and a giant dragon's claw hauls itself out of it, falls and rakes across everybody in front, while the hands rake on | ours (`GunSources/DragonClaw`). Built 2026-12-31 (rule `MeleeRules/DragonClaw`, damage 420, VFX.md 151), not played, unpublished; its bundle is not on sale |
| Mythic | **Tornado Fist** (picked 2026-12-05; not built, no longer the store's exclusive since the Shark Launcher took that place on 2026-12-07: dropped 2026-12-30: the Dragon's Fire Tornado takes its idea, PlanAbilities.md) | a gauntlet with a living tornado wound round the forearm (the arm is the storm). Every cast is a punch: the tornado unwinds off the arm and a small one wanders down the aim at a walking pace for about 2 s, seen travelling, sucking in the bodies on its path, whirling them up and throwing them out of its sides (each thrown within about half a second and not picked up again for a moment: a move, never a hold). Every 6th cast is the giant tornado, its charge the arm's storm growing thicker and climbing to the shoulder. A boss is not lifted: the tornado parks on it and grinds it. The only thing that travels through the crowd lifting it. Not a staff, so tier 4 keeps one staff | to build in the kit: a chunky gauntlet with a mesh twister spun as a piece and wind streaks riding the Handle (`heldRide`); mock-ups of the twister first. Needs a travelling zone that lifts and throws (section 4), its own punch hold |

### The melee round (2026-12-29, nothing built)

The user: more weapons that do not really shoot (as the Spatula, the Boombox, the Electric Guitar), of different
rarities, plain Uncommon ones too. Before it: 5 of 36, none under Epic, and tier 4's only one a bundle's. "The
user's" = they picked it; "proposed" = in the list they called good, not yet picked by name. No numbers run.

**Plain melees share one plain swing, as the plain guns share bullets**: "no two kill the same way" is for the
specials. Each still sends a short slash out past the blade (section 2), and deals a boss no less than its tier's free
gun (Balance.md section 3).

| Tier | Rarity | Name | What it does | Status |
| --- | --- | --- | --- | --- |
| 1 | Uncommon | **Knight Sword** | quick cuts left and right at everything close in front; between the UZI and the Revolver | **in the game 2026-12-30** (won: 1,000 kills, since 2027-01-01), sounds picked and in |
| 1 | Rare | **Yo-Yo** | thrown out, spins in the crowd a moment, snaps back: hits both ways, one out at a time | **in the game's files 2026-12-30, unpublished** (won: 5,000 kills) |
| 1 | Epic | **Boxing Gloves** | fast left and right punches, each a giant glove on a spring that hits one body very hard: the melee for bosses and big bodies | **in the game's files 2026-12-30, unpublished** (black market, worth 2,600 Gems) |
| 2 | Uncommon | **Mace** | a slow overhead blow on a small circle ahead; between the SMG and the Pump Shotgun | **in the game 2026-12-30** (won: any boss), sounds in |
| 2 | Rare | **Frying Pan** | a smack at what is close in front, and what it breaks flies on as a spray of bricks into those behind: a shotgun made of monsters. Not the Spatula's (whole bodies batted, bowling over a line). First pitched as knocking thrown things back: nothing throws on waves 4 to 9 (the first is the Cursed Priest, wave 10), and his orb's hitbox is its floor circle | **in the game's files 2026-12-30, unpublished** (won: the Red Queen) |
| 3 | Uncommon | **Spear** | a long narrow stab through a line; between the AK-47 and the Sniper | **in the game 2026-12-30** (won: the Broken T-Rex), sounds picked and in |
| 3 | Epic | **Katana** | each swing sends a wide slash that marks what it cuts; every 6th, every mark is cut again at once. Plain steel, no petals (`sakura_ghostkatana` a reference). First pitched as tier 4's Legendary: moved so that it and the Scythe are not two big blades in one tier, and a light blade is not "heavy" | **in the game's files 2026-12-30, unpublished** (black market, worth 6,500 Gems) |
| 3 | Legendary | **Vacuum** | sucks the crowd in front toward you, swallows what it kills, and blasts it all out when the tank is full | **in the game's files 2026-12-30, unpublished** (black market, worth 8,200 Gems) |
| 4 | Rare | **Lawn Mower** | pushed ahead, mows what it touches, harder on the move; the bricks spray out of its side into the rest | **in the game's files 2026-12-30, unpublished** (won: 25,000 kills) |
| 4 | Epic | **Jackhammer** | pounds the floor ahead, the broken patch growing while you stand your ground; takes the Ice Hammer's slot (the Freeze Ray has its trick). Never the Double Axe's crack line | **in the game's files 2026-12-30, unpublished** (black market, worth 17,500 Gems) |
| 4 | Mythic | **Scythe** | see below | **in the game's files 2026-12-30, unpublished** (day 28 of the daily rewards) |

**The Scythe**: taller than its holder. Wide slow sweeps, and a body left under about a fifth of its health is reaped at
once (never a boss). Each reaped body's soul, a pale wisp, is seen flying to the blade and lights it a step; the blade
full, the next swing is the Harvest: a giant ghost scythe sweeps right round its holder. A blow on a boss lights it too, so
it comes in a boss fight. A sweep, never a slam (the Minotaur's Ghost Axe). No blood: bodies break into bricks
(`ContentRating.md`). Scored between the Eye Book and the Skull Staff. **Got only on the daily rewards' day 28** (the
user, 2026-12-30; below), never a bundle's.

**The other eight** (Yo-Yo, Boxing Gloves, Frying Pan, Katana, Vacuum, Lawn Mower, Jackhammer, Scythe) were judged in five
rounds on `Assets/effects/melee/specials/review/Melee_weapons.html` and went in together on 2026-12-30, every attack and
sound with the user's yes (Architecture.md, "The special melee weapons"; `specials/game/README.md` is what was done). The first play in the game sent back five things (2026-12-31: trails, gloves' lines, katana's legs, the lobby's floor, three weapons' sounds): all done that day (VFX.md 146, Sounds.md 8).
**The four of Epic and Legendary are sold only at the black market**, as every weapon of theirs is (`IsBlackMarket`), for
shards or for Robux (the user's yes, 2026-12-31; `BlackMarketCore.ROBUX`: 49, 299, 349 and 499), each a gift too.
GOOBER lends the Scythe alone of the eight: the Gloves hit one body a punch, the Katana, the Vacuum and the Jackhammer are
held by their pace, not their damage (no gift beside a big weapon), and the Rare ones are under what he lends.

**For later**: Grabber Claw (tier 2 Rare: grabs one body and swings it through the others; the Pan took its slot),
Paint Roller (tier 3 Rare: a wet stripe that hurts and slows, never like an enemy's warning), Cymbals (tier 1
Legendary: two waves that crush what is between), Umbrella (tier 2 Rare: opens, shoves, softens a blow), Wrecking Ball
(tier 4 Mythic, a bundle's). Left out: a Chainsaw (the age rating).

### The Uncommon melee weapons (2026-12-29, models only)

The user: "We will be doing melee weapons now. Make 3 of them. The knight sword, Mace and Spear", then "These weapons will be uncommon rarity, so they should look uncommon". **Knight Sword** (6 studs, held in both hands since its swings' third round, long and slim as the user's own photo), **Mace** (4.4, one hand), **Spear** (9, two hands): previews in `Assets/models/GunRemakes/{KnightSword,Mace,Spear}`, brief `GunSources/PackRemade/MELEE.md`.
Plain soldier's gear: worn steel, black iron, one quiet material; no gold, glow or skull. **Liked** ("Good, I like them", the same day). Tiers and attacks: the melee round's table above. **Open**: their holds and swings (seen so far in the Spatula's and the Double Axe's).
Next, asked for the same day: the Katana, the Boxing Gloves and the Frying Pan, "having them look good for their respective rarities": brief `GunSources/PackRemade/MELEE2.md`. Made and shown 2026-12-29 (Katana 6.5 studs, violet and dark blue; gloves cherry red on a spring, 3 studs at the punch; pan copper, our skull pressed in its bottom), waiting for the user's word; what each wants from the code is at that brief's end. The gloves were sent back once ("Pixels don't connect correctly") and laid again.
Then the Yo-Yo, the Jackhammer and the Scythe (the user: "Yes, go on", 2026-12-29): brief `GunSources/PackRemade/MELEE3.md`. Made and shown the same day, waiting for the user's word. The user's word on the Jackhammer: its throttle joined like the Minigun's handle (done). Then the Vacuum and the Lawn Mower ("Yes, go on", the same day; brief `GunSources/PackRemade/MELEE4.md`): made and shown; two overlaps on the Lawn Mower sent back and mended. **All eleven models of the round are made, previews only; next their holds and swings** (open: a bag instead of the Vacuum's tank).
**In the game's files since 2026-12-30, unpublished** (the user on round 7: "Yes, add the swings into the game"; the Spear's arms as in round 6): Architecture.md, "The plain melee weapons". Game 3886 and Lobby 3845 saved; the AFK place was closed (its gold guns and the three effect kits are missing there).
**The three Uncommon ones' holds, swings and effects** (2026-12-29): `Assets/effects/melee/` (`BRIEF.md` the rules, a folder a weapon with its `meleeSpec` / `meleeFx` / `make_kit.py` / `NOTES.md`, `shared/` one swing engine and one film stage, `film.sh`, `check.sh`, `join.sh`), film `preview/melee_swings.mp4`. Five rounds the same day, the fifth not judged yet: what is settled is `BRIEF.md`'s first part, the method Viewmodel.md 29 and Animations.md 89. **The Knight Sword is held in both hands, straight up, as BeACastleLord's.** Open: that size on the screen or smaller; the other eight melees' holds and swings, by the same method. Left: sounds, balance, the R15 body, Studio.

### The pairs: a weapon in each hand (2026-12-31: all four picked, models, holds and animations made and shown as films, `Assets/effects/pairs/`, Viewmodel.md 32, Animations.md 92; next the user's word, then numbers, sounds, the game)

The user: "I really want to add double arms weapons, like a double barrette, double smg". **A pair needs a reason to be
two**: one that only shoots twice as fast is the same gun with a bigger number, so only the cheapest is plain.

| Tier | Rarity | Name | What it does | Status |
| --- | --- | --- | --- | --- |
| 1 | Rare | **Twin Pistols** | left, right, left, right, each hand kicking on its own shot; plain, as the SCAR is. **Takes the Multi Pistol's place** (the user: "the multi pistol is ~bad, we can replace it"): its price (1,200 Gems), its place in the Arsenal Bundle, its shards and its loaner row | **On since 2027-01-01, the Multi Pistol gone** (the user: "remove the multi pistol to be replaced with the twin pistols"); its own sounds (picked: C) in the same day (Balance.md, "A weapon in each hand"): 16 damage every 0.24 s scores 1.56, 73 into a boss. The Multi Pistol the same day: 1.50 and 55, and only 1.07 on the smallest crowd, under the UZI's 1.50 |
| 4 | Legendary | **Drum Sticks** (the user's, in place of the Magnet Guns offered: "it appear ghost drums and the whole thing everytime it lands") | see below | picked, tier and rule too ("Yes, I like it"). On since 2027-01-01: 115 a beat, the skull 3 times it, a boss 4.7 times, worth 23,000 at the black market: scores 8.07, 1,858 into a boss (Laser Cannon 7.68 at 21,000, Eye Book 8.42 at 26,000) |
| 2 | Epic | **Twin SMGs** | each hand shoots a different monster: the right one what is aimed at, the left the next nearest to the aim; with one body there, both on it | On since 2027-01-01: 16 damage every 0.067 s, no pierce, worth 3,600 at the black market: 3.14, 264 into a boss (Auto Shotgun 3.10, Whip 3.11) |
| 4 | Legendary | **Twin Miniguns** | two streams start wide and close like scissors on the aim, then sweep out again; both stay on a boss. The Minigun's shots a second in all, each harder, never twice as many | On since 2027-01-01: 90 damage every 0.05 s, pierce 8, worth 20,000 at the black market: 7.51, 1,980 into a boss (Harpoon Gun 7.42, Laser Cannon 7.68) |

**The Giant Hands** (tier 4, Mythic, FINAL BOSS's prize and never sold; in the game since 2027-01-01, unpublished): The Core's heart floats in the middle and each of the player's arms, a blocky stone arm cut in two with no hand, moves one of his
giant hands: the left arm is the left hand. By turns a Slam and a Grab, every 6th shot a Clap of two. 1,100 a hit, 0.85 s. What the user settled: "maybe the core in the center and the hands do the motion of the hands that appear", "stay with the
blocky character arm ... in two parts like cutted, without hand", the H sounds, "add it into the game with the gold skin" (arms, heart and giant hands are all gold). Code: `GiantHandsCore`'s head; Architecture.md, "The Giant Hands".

**The Drum Sticks** (changed by the user on 2026-12-31, after the first films: "I was expecting that the drums appear where the player draws the sticks, and that makes a shockwave ... stops in a invisible drum that appears there ... I
don't want the entire drum to appear, only the part that was hitted and a little around it, then disappears slowly, for the second attack the other drum gets lighted up and punched, then the plates"): an invisible kit stands round
the player. Each beat a stick comes down on ANOTHER drum of it, stops on it, the part it hit lights up and goes out slowly, and a shockwave runs out ahead from there: a drum's rolls wide over the floor, a cymbal's is thin, fast and goes farther. **The kit is a mirror and each hand keeps to its side** (the user: "I don't like how
the ghost drums appear more on one side"): right and left low drums, right and left toms, right and left crash, then both sticks on the bass drum with the skull (a full ring, the biggest, that throws bodies back), then one beat of rest. **Nothing stands inside anything** (the user: "everything is spaced and not one thing inside another"): the skull whole and biggest in the middle, the low drums beside it, the toms behind it, the crashes OVER the toms as on a real kit (seen in front of them, touching nothing: that is right, and spreading them too was sent back); `drums/spacing.py` measures it in both views. **Eight even steps, so it is a bar of music** (the user: the drums "should sound good
like music, just like the guitar or the boombox"): the sounds are written as one piece in one key. **They are the band's drummer, drums alone** (the user: "it can be used in a squad with the guitar and the boombox, but the drumsticks already have all the sounds of a band, which is bad"): no guitar, voices, horns, claps or bass in them; **picked: round 3's D, The Showman**. The three guns' sounds are picked: C for all. (Gone: the giant drums that landed on the crowd.) Not the Boombox's (one ring round its holder, the same each beat) nor the Electric Guitar's (a cone that shoves). Rarity: the user's "mostly the same rarity as the electric guitar and boombox". Tier 4 so that the
band climbs a tier each (Boombox 2, Guitar 3, Drums 4).

**To build first**: a hold with a gun in each hand (one Muzzle and both hands on one gun are taken for granted by the
flash, casings, recoil, first person and the pictures); the Dragon Claw's mirrored left hand is where it starts. The Twin
SMGs' split needs nothing on the wire: `Weapons.Fire` already sends where each shot aims.

**Left out**: two Heavy Snipers (they fill the view, no way of their own), Twin AKs (tier 3 is full), twin shotguns
(overlapping blasts were the Dragon Claw's, until its swipe became one arc).

### Prizes for the daily rewards' days 14, 21 and 28 (picked 2026-12-30, in the game's files the same day)

The user asked what would be wanted on those days by a player who probably has a really good weapon by then, a weapon,
a piece or something else, and had this kept. **All three picked by the user on 2026-12-30.** Today they pay 5,000 Gems,
7,500 and a Boss shard, 10,000 and two (Balance.md section 10). A regular earns about 6,700 a day (section 18), so has had about 94,000, 140,000 and
187,000 by then, and the best weapon on Gems (the Eye Book) is 26,000: each prize is a day or so of playing. **So they
give what Gems cannot buy**, and a weapon only if it beats the Eye Book.

| Day | Prize | Why | Settled, and what it starts from |
| --- | --- | --- | --- |
| 14 | **War Horn** (accessory, Epic): fills with kills, then blows by itself, shoves back everything around its wearer and speeds up their attacks for a few seconds | helps whatever weapon they hold; no accessory does crowd control, and the free ones stop at Rare | an exception to "pieces come only from bosses and bundles" (PlanEquipment.md section 1), the user's yes. It takes the horn from "the next" bundle there, whose Call to Arms was another trick (wider melee swings) |
| 21 | **Mine Cart** (ride, Legendary): throws sparks, tips on turns | they have power by now and want something to show; the whole lobby sees a ride | starts from the Cart Crab's cart |
| 28 | **Scythe** (tier 4 Mythic, the melee round above) | over the Eye Book, so an upgrade even for them; under the Skull Staff and the Double Axe, which are paid. On the calendar from day 1, a reason to come back | **day 28 only, never a pass** (the user: "its an unique prize that will make players stay ... better a retention to day 28 instead of someone buying everything in day 1-3 and not playing anymore") |

- **Where they stand (2026-12-30): all three in `src` and in the three places, not published.** War Horn: blast A, its front in studs (the first texture, streaks that dripped, was "not on our style"), its sounds
  picked, played on the range by probe; `Assets/effects/warhorn/INGAME.md`. Mine Cart ("I like the minecart"): rides as the Animal Box's do, worn by probe in the Lobby, its sounds C for all, played by probe in the Lobby 2026-12-31, ridden by the user ("They are good"). Days 14 and 21
  give them (`DailyRewardsCore`), each held already pays 2,500 more Gems. **Left**: a phone.
- **The Gems stay on top**, so no day pays less than now. The 28 days over again, a prize already owned pays extra Gems
  in its place, how many not set.
- **To build besides the three**: `PrizesCore` has the kinds (`Equipment`, `Cosmetic`), but the daily rewards have given
  only a gun, Gems, spins and snacks so far: their screen's cards for a piece and a ride are to check. The Scythe is
  `TGun.IsDailyPrize`, never sold for Gems.

### The Skull Staff: what to build (2026-12-06)

Built the same day. Kept as **the method for a homing weapon** (and any Mythic tuned to a reference gun):

- **The target before the code**: its score within about 1% of the gun it stands beside (the Double Axe's), its boss
  figure near that gun's and under the cap (Balance.md section 9, step 4), and **its own shape**: a melee waits for
  the few and mows the thick; a hunter finds the few, and its bites a second cap it in the thick (aim near the Machine
  Gun's kills into 6 bodies and the Eye Book's into 45).
- **A homing shot bites a body once**: each skull bites bodies it has not bitten; with only a boss in reach it bites
  it once and burns out ("three bites into a boss" put a boss far past the cap).
- **What sets the numbers**: a bite either kills a crowd body or is wasted, so find the damage that kills every common
  body of the tool's crowds in one and stop there; the crowd score is capped by bites a second (cast rate, skulls a
  cast, bites a skull are the knobs); a flight seen travelling is slower than a jump, and the tool counts it. A boss
  figure past the cap is scaled with a `BOSS_SCALE`, which keeps the crowd score and the boss figure apart (or, as
  built, set by the cast rate).
- **The tools first** (Balance.md section 5): the spell in `tools/lune/crowd.luau`, dealt as the server will deal it
  (a rule the tool models has to be one the game plays); a `bossDps` branch in `guns.luau`; an overrides file until
  it lands.
- **The game, in order**: a Core with no engine object at load (the tools read it); the server's spell (one
  `DamageMultiple` a tick for every bite), **the server planning each hunt from its bodies and telling every client**
  (the skulls are then steered onto the bodies as each client draws them; the bites already on their way counted,
  `TPrey.Left`); the range; the client's caster and effects; the hold (its own when a shared one tips wrong); the model
  with its grips placed on a stand-in and its winding checked; its data and the weapons screen's ? lines
  (`WeaponsController/Specials`); its bundle in `ShopCore` and the store icons; its sound round.
- What it went another way on: reaches had to be long and the skulls quick to find a few bodies spread wide.

**Summons go to a class** (the user, 2026-12-02: "a summon thing would be better for a class"): the Summon Book's
spirit helpers are a class ability idea, never a weapon.

### The Boulder: what to build (2026-12-07)

Built (the user: "the most satisfying and juicier it can be"). Numbers in `BoulderCore` (`STAGES`, a row a throw).
What the user said, which still binds a change:

- **Held by power, not by the hand** (round 2: "It should be floating above / forward the hand, not held with the
  hand, it is constructed with like psychic powers just like an earth bender"): the rock floats over and ahead of the
  open hand on a spring of its own, its debris in the gap (Animations.md 48; first person low on the right and
  bigger, Viewmodel.md 26).
- **Slow forming pays a bigger blow** (round 2: "The construction of the boulder should be slower and smoother and to
  balance it its destructive power should be bigger and stronger ... more effects on 'creating' the boulder, some
  smoke some parts snapping in"): formed from stones torn out of the floor round its holder, swirling round it before
  they snap in, the floor broken where they tear out (VFX.md 81). Its effects are the Gargoyle kit's: no new templates.
- **The timed press** (rounds 3 and 5): only the first press that goes down while the rock forms counts (a held
  trigger or auto-fire never presses, so mashing never wins); inside the window the rock rushes whole and **is thrown
  as it completes** ("doing click right should also fire it when it finishes building it up"), harder and bigger;
  the window's opening is shown on the rock (a glint of rays, the rock beating bright until it shuts: "where I need to
  click?"); a press too early cracks the rock and it waits for the plain rhythm. The server judges it from when it
  took the last throw, so the ping falls out. Scored both ways: every press timed under the next starter, the plain
  rhythm lower. A bigger rock glows brighter and is burnt darker; the timed swell is smooth.
- **The look the user picked** (`Assets/models/GunSources/Boulder/concepts/crystal_core/raw_2`, held as
  `held/raw_2`): a rock built of pieces torn from the ground, every join a glowing amber seam (the Gargoyle's glow, not
  the cyan of the user's reference picture), whole on top, broken open underneath onto amber crystals pointing down,
  debris falling from the break, a small dark skull carved in front (the weapons' mark). Throws 1 to 3 use
  `BoulderSmall`, 4 to 8 `Boulder`. **The pieces are the effect**: the rock forms from them and bursts along the same
  seams, so it rides one heart part with every piece welded to it (CLAUDE.md, "A thing of many parts").
- A boss stops every rock. Not a rock left standing as a wall (Stone Ward's) or shards from standing stone
  (Shatter's): the class has both. Its glow and burnt stone only show when filmed with its SurfaceAppearance
  (`Assets/effects/boulder/local_rock.luau`).

## 4. What has to be built

Build a piece and the weapons on it come together. A weapon in brackets is one of section 5's ideas. Built pieces are
listed with where they live, so the next weapon reuses them.

| Piece | Weapons | Where, or what it needs |
| --- | --- | --- |
| A melee swing | Spatula, Whip, Ice Hammer (Magnet Hammer, Ghost Katana) | built: a `TGun.Spell` swung in code, Hold "Melee" (`spatulaMotion`), the sector in `SpatulaCore`. A hammer is a new spell and motion on the same hold |
| A slam ring | Boombox, Ice Hammer (Magnet Hammer, Lava Hammer) | built: `Spells/Beat`, a front run out from the holder's feet (`BoomboxCore.Front`), on the holder's floor only. The Ice Hammer's can take it |
| A cone in front, floor jets across it | Electric Guitar | built: `GuitarCore.InCone`, `HitFront` (a GRACE past what is drawn), `FireHitFront`, `Jets` traced on every side over the floor (up a stair, never past a wall) |
| Dice rolled along the floor | Dice Cup (Bowling Ball) | built: `DiceCore.Throw`, a roll traced a stud at a time over the floor, the same on every side from the shot's seed |
| A short slow | Boombox, Glue Gun | built: `EnemyMovementService.Slow` (never a boss, the stronger slow kept) |
| A carry pose of its own | Boombox, Dice Cup, Electric Guitar | built: posed in code through `ViewmodelController.Posers`, one Poser a hold |
| A pull | Eye Book (Magnet Hammer) | built: `EnemyMovementService.Push` the other way, weighed by the body (a boss does not move); its worth measured in `tools/lune/run.luau` (bodies that reach the player) |
| A throw from the hand | Fireball, Potion Flask, Boulder (Star) | built: Hold "Throw" / "Cast" posed in code; the thing leaves the hand at a fixed release so every side starts its flight together |
| Ground zones | Potion Flask (Lava Hammer, Meteor Staff) | built: `Spells/Flask`'s puddles on one beat so piled zones do not stack, ticks that stagger nothing |
| Chain hits | Lightning Staff | built: `TGun.Chain`, `GunsCore.ChainOrder` |
| Homing shots | Skull Staff (Star, Dragon Staff, Bee Gun) | built: `SkullStaffCore`, hunts planned by the server and told to clients (`Weapons.Skulled`) |
| A bolt that sticks and blows later | Hand Crossbow | built: `TGun.Stick`, `CrossbowCore` |
| A beam | Laser Cannon (Laser Minigun) | built: `TGun.IsBeam`, short ticks down the whole line joined into one beam on each client; no new event |
| A carry along a line | Harpoon Gun | built: `EnemyMovementService.Carry` (a carried body moves up to `CARRIED_SPEED_CAP`, 150) |
| A hop from body to body | Frog Launcher | built: `FrogCore.Plan` on the lob's arc, planned by the server |
| A throw that grows and starts again | Boulder | built: the every-Nth count read for a size |
| A timed press | Boulder | built: `BoulderCore.Judge`, `WeaponController.Press` |
| A charge before the shot | Freeze Ray | built: `TGun.Charge`, `Weapons.Charge` relayed as `Weapons.Charging` |
| A launch on the kill | Spatula, Nail Gun | built: `Client/Utils/launches` |
| A travelling zone that lifts and throws | Tornado Fist | **not built**: the Eye Book's pull, a short carry round its middle, the throw through `launches` |
| Summons | none | a class's ability, not a weapon (section 3) |

## 5. More ideas

Not on the roster. Each says where it would fit and what it clashes with. **With a model** (rendered in `more.png`):

| Name | Fits as | What it does | Model | Note |
| --- | --- | --- | --- | --- |
| Triple Pistol | tier 1 Rare | three barrels side by side, all firing straight | `vs_pistol_3` | close to the old Multi Pistol, which was taken out |
| Spoon | tier 1 Mythic | a bonk that launches | `spoon_of_death` | the Spatula's twin, a plainer model |
| Moon Dagger | tier 2 | thrown like a boomerang, cuts through the line out and again on the way back | `lunar_crescent_dagger` | a return flight |
| Poison Rifle | tier 3 | shots leave poison puddles | `vs_rifle_alchemy` | the Potion Flask's puddles: one or the other |
| Lava Hammer | tier 4 | the slam cracks the floor into lava that burns whoever walks in | `molten_obsidian_hammer` | slam ring plus ground zone; a second hammer beside the Ice Hammer |
| Magnet Hammer | tier 2 or 4 | the swing pulls the crowd in toward you, then the slam blows it apart | `magnet_hammer` | toward you keeps it apart from the Eye Book's gather, but only just |
| Ghost Katana | tier 3 or 4 Mythic | each swing throws a slash of pink petals through a wide line | `sakura_ghostkatana` | mostly fits on the melee swing (big `Pierce`, `HitRadius`) |

**With no model yet:**

| Name | Fits as | What it does | Note |
| --- | --- | --- | --- |
| Saw Launcher | tier 2 or 3 | saw blades bouncing between walls and bodies | ricochet is new; too strong for a free twin (a Legendary, Mythic or bundle's) |
| Chicken Gun or Rubber Duck Launcher | tier 1 or 2 | a meme gun whose ammo explodes with a squawk | splash fits today; its sound is the point |
| Railgun | tier 4 | one shot through the whole map | the Laser Cannon's lane; a hum before it fires is a charge |
| Dragon Staff | tier 4 Mythic | a small dragon flies ahead breathing fire | summons are a class's |
| Meteor Staff | tier 4 | a meteor where you aim | close to the Orbital Cannon: smaller and often, or skip |
| Laser Minigun | tier 4 | a beam that thickens the longer it is held | the Laser Cannon's beam: one or the other |
| Flamethrower | tier 2 or 3 | a short cone of fire that sets the crowd burning | its burning is close to the flask's puddles, its cone to the Guitar's |
| Bowling Ball | tier 1 or 2 | rolled along the floor, bowls through every body to a wall | its roll is the Dice Cup's |
| Star | tier 1 | a glowing star flicked overhand that curves onto the nearest bodies | homing and a throwing hold; was the Star Book |
| Prism Gun | tier 3 | a beam that splits into a rainbow fan at the first body | a split where it hits |
| Bubble Blower | tier 1 to 3 | slow bubbles that hang where they stop; a body walking into one pops it | a plain pick for a free twin (the user kept it); offered for the Mandrake as Bog Bubbles |
| Sap Gun | tier 2 or 3 Legendary | gold sap glues a clump together; a blow on any body of it hurts all of it, the team's shots too | offered for the Mandrake; the only weapon that shares damage, part of its worth the team's (the balance tool does not count it) |
| Leaf Blower | tier 2 | a cone of wind; bodies slammed into walls or each other take the damage | its cone and shove are the Guitar's |
| Shrink Ray | tier 3 or 4 | each hit shrinks the body a step; at the smallest it pops | too strong for a free twin |
| Paintball Gun | tier 2 or 3 | painted bodies take more from everyone | team support the balance tool cannot count |
| Water Gun | tier 2 or 3 | soaked bodies slow a little and conduct (the Lightning Staff jumps further) | its plain take (a stream that slows, no combos) is a pick for a free twin (the user kept it) |
| Pirate Cannon | tier 3 | a cannonball that skips, a blast at each skip | the Grenade Launcher's bounce |
| Spike Ball | tier 2 | a ball on a chain swung round you | around you, as the Boombox is |
| Bee Gun | tier 2 or 3 | bees that chase a body and sting | homing and summons |
| Chicken Wand | a Mythic's big move | a body turned into a chicken that cannot attack | a hold: only as a rare move on a cooldown |
| Mine Launcher | tier 3 or 4 Epic | sticky mines on the floor, up to 6, each blowing when walked over | the only trap, but shot into a crowd it is the Rocket Launcher with a delay |
| Plasma Gun | tier 3 | a slow glowing ball burning through every body on its line | the Laser Cannon's line made slow and seen |
| Nail Gun | tier 3 | fast nails through two bodies; a kill is nailed to the wall behind | the plainest: a fast rifle whose kills show it |
| Glue Gun | tier 3 | blobs that splat and slow the bodies pressed together | the Boombox slows round you: this is aimed |

**Dropped or taken**: the Tesla Gun (the Lightning Staff's chain), the Firework Launcher (the Rocket Launcher in other
colours), the Spear Gun (became the Harpoon Gun), the Shark Launcher (built, section 3). Ruled out for tier 3: an
acid or poison rifle (the flask's poison), a shock rifle (the debuffs' Shock is the Lightning Staff's chain), a
snowball gun (Survive a Million Monkeys' Snowmaker).

**The Gold Guns pack is better as skins** (`TGun.Skins`): a Gold AK-47 or a Gold Sniper on the guns already in, so no
two weapons kill the same way. Its M79, RPG-7 and Vepr-12 were used as references only.

## 6. The models

- **Formats.** The Tugkandeman weapons and the Gold Guns are Blockbench files (`.bbmodel`), as the BlockyGunz pack
  was (Models.md section 20 is the way in). The grimoires, the flintlocks and the Lightning Staff are Minecraft item
  models (`.json` plus PNGs): open each in Blockbench and save it as a `.bbmodel` first.
- **Glow.** These packs keep what glows in a separate `<texture>_e.png`; in game it is the emissive mask (every gun has
  one: `gunSpin`'s heat). The renders merge it in.
- **The Ghost Katana's UVs** are written for 32 while its texture says 64: read at 64 its blade does not show.
- **Animated textures** (the Magnet Hammer's sparks, the Ghost Katana's petals, the Poison Rifle's flask) are strips of
  frames; the renders show the first.
- **Licences.** The SamusDev pack (Lightning Staff's reference) allows editing for "your servers or contents" and
  forbids reselling; written for Minecraft, so confirm a Roblox game is covered. The Tugkandeman, grimoire,
  voxelspawns and Gold Guns folders hold no licence file: confirm each before an upload of a pack model.
- **Renders.** `candidates/render.py` draws them through `bbrender.py` (`Assets/models/GunSources/StarterMinigun/`).
  Each card is sized to its own model, so sizes do not compare across cards.

## 7. Order of work

For each new weapon, in order:

1. Its place: tier by its kind, rarity inside the tier, its free twin if a bundle keeps it, its clash with every
   weapon on the roster (sections 2 and 5).
2. Its numbers with an overrides file in `tools/lune/guns.luau` (Balance.md section 5), then `one_gun.luau` to tune
   and `guns.luau` once for the table; the method for a homing or Mythic weapon is "The Skull Staff: what to build".
3. Its model (section 6; Models.md 18, 21, 23 for a kit gun), shown as concepts or mock-ups first where the look is
   open.
4. Its effects and motion (filmed offline), its data and the weapons screen's ? lines, its bundle if any.
5. Its sound round: a weapon stays silent until then.

**Open**: the pairs (section 3): their numbers, holds and effects; the melee round (section 3): the proposed rows; the Ice Hammer's trick and slot; the Flare Gun's VIEW stand in the lobby.
