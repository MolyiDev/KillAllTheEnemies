# Weapons (plan)

The special weapons above each tier's plain guns: what each one is, which model it uses, and what has to be built.
Planned on 2026-11-30; only the rarity by tier (section 1) is done. Balance.md is the method for the numbers; this file is what to make.

The models were picked by the user from renders of the downloaded packs (`~/Downloads/models`):
`Assets/models/GunSources/candidates/preview/` (`tier1.png` to `tier4.png` the roster, `more.png` section 5's ideas,
`books.png` every grimoire closed and open; `render.py` beside it draws them again). **The user's picks:**
the Multi Pistol, the Spatula, the Ice Hammer, the Lightning Staff and the grimoires. The other ideas stay in the plan
too (the user, 2026-11-30: "I like your other ideas too"). On 2026-12-02 the user turned three of the grimoires into
things thrown from the hand (the Fireball, the Star, the Poison Flask), gave the Summon Book's summons to a class, and
moved the Ice Hammer to tier 4 ("two hammers in one tier is strange"): the Eye Book is the one book left. On
2026-12-03 the user picked four new ideas: the Whip, the Boombox, the Dice Cup and the Electric Guitar (the last two a
music theme). They took tier 2's open Epic and the places of the Flamethrower, the Magnet Hammer and the Ghost Katana,
which went back to section 5. A new look on a way of killing already in is not a new weapon: the Firework Launcher was
turned down as the Rocket Launcher in other colours. On 2026-12-05 the user added three to tier 4: the **Skull Staff**,
the Lich bundle's own Mythic, a beast at the Double Axe's level (the Eye Book leaves the bundle for Gems); the
**Harpoon Gun**, an Epic for the Arsenal Bundle so it no longer gives a Legendary; and the **Tornado Fist**, a Mythic
sold in a pack of its own. The Shark Launcher, offered beside the Tornado Fist, waits in section 5. On 2026-12-06 the
user gave the **Poison Flask** to the Witch, as a bundle's weapon (which pack is still open: section 3), and picked the
**Flare Gun** as the tier 3 Epic that free players buy in its place. **A free twin is a step below the weapon the bundle
keeps** (the user, 2026-12-06): the Saw Launcher, the Shrink Ray and the Shark Launcher, offered first, were "even better
than the paid one", so a twin is a plain trick on pieces already built, never a showpiece. The Flare Gun was built as that twin the same day, then moved to tier 1 as a second Epic, free for Roblox Plus members: a flare pistol after the Grenade Launcher read as a downgrade (the user: "look at the big picture ... it's good for the tier 1"). **A weapon goes in the tier its kind belongs to** (pistols, shotguns and SMGs, rifles, heavy) and reads as an upgrade on the weapons below it there; tier 3's Epic twin is the **Freeze Ray** (picked the same day from section 5's candidates, which stay there).

**A bundle's weapon sits by its class's rarity** (the user, 2026-12-07): the Witch (Uncommon) has tier 3's Epic (the
Poison Flask), so the **Gargoyle** (Epic) has tier 3's **Mythic**, the **Boulder** (section 3), and the next Rare class
(the Mandrake) a tier 1 or tier 2 Legendary or Mythic, or tier 3's Legendary. The Minotaur (Legendary) and the Lich
(Mythic) have tier 4's Mythics. A rifle was offered first and turned down: "a rifle for a gargoyle is not really going
with the theme"; the Gargoyle throws big rocks. **The Boulder is close to the Fireball (a ball over the palm, bursting
on a body) and that is fine** (the user, 2026-12-07): "a different tier and a different element".

**One tier a class rarity** (the user, 2026-12-08): the Witch's **Poison Flask** moves to tier 1, still Epic (a hand
throw beside the Fireball, and a tier 1 weapon fits the 99 R$ Starter Pack's price), and the Mandrake (Rare) has
tier 2's Mythic, the **Frog Launcher** (section 3). The classes now climb with the tiers: the Witch in tier 1, the
Mandrake in tier 2, the Gargoyle in tier 3, the Minotaur and the Lich in tier 4. Two other Mandrake weapons were
offered beside the frog and stay in section 5: the Sap Gun and Bog Bubbles (the Bubble Blower in swamp gas).

## 1. Rarity is by tier

A gun's rarity says how special it is **inside its tier**, not among every gun in the game (the user, 2026-11-30:
"they are uncommon in their tier"). Every tier reads the same:

| Rarity | In every tier |
| --- | --- |
| Common | the free starter |
| Uncommon | the plain paid guns |
| Rare, Epic, Legendary, Mythic | the special weapons below, each killing in its own way |

- **Done (2026-11-30):** the AK-47, SCAR, Sniper, Heavy Sniper and Machine Gun went from Rare to Uncommon, in their
  data, in `GunSources/BlockyPack/guns.py` and by folder (`GunsCore.GetModel` loads from
  `Assets/models/Guns/<Rarity>/`, so their models moved to `Uncommon/`; `Rare/` is empty until the specials). Balance.md
  section 2 says the new rule.
- **Done (2026-12-06):** the SCAR went back to Rare (the user: "make the scar a rare weapon, don't care if it doesn't
  have something special"), as the free rewards' prize and no other way's (`TGun.IsFreeReward`): 7,500, 34 damage every
  0.125 s, its model in `Rare/`. A plain gun kept Rare for being a prize, not for a trick of its own.
- **The shop's featured gun is gone** (the user, 2026-12-05): the rotating gun of three days (Heavy Sniper, Machine
  Gun) and its two products (Featured Legendary 449 R$, Featured Mythic 899 R$, and their gifts) were taken out of the
  shop; its hero card turns through the class bundles only. The four products were taken off sale on
  Roblox the same day.

## 2. Limits to design inside

- **The ladder caps power in tiers 1 to 3.** Every step of a run must be a step up (Balance.md section 1), so even a
  Mythic pistol has to lose to the Double Barrel. Only tier 4 has no gun above it; its cap is that a boss fight never
  drops to about a minute (Balance.md section 9, step 4).
- **There is not room for four more steps in tiers 2 and 3.** Balance.md section 3 wants every pricier gun of a tier
  to score above the one before, by 5-15%. Between each tier's best paid gun and the next starter (scores of
  2026-11-29):

  | Tier | Best paid gun | Next starter | Room | Guns that fit at 5% steps |
  | --- | --- | --- | --- | --- |
  | 1 | Revolver 0.90 | Double Barrel 1.59 | x1.77 | 11 |
  | 2 | Pump Shotgun 2.44 | Assault Rifle 2.82 | x1.16 | 2 |
  | 3 | Sniper 4.31 | Starter Minigun 4.70 | x1.09 | 1 |

  **Open, the user's call.** The recommendation: rarity buys a new way to kill and a look, not more score. Every
  special scores at least its tier's best Uncommon and under the next starter, and the specials of one tier sit side
  by side in that band, each strongest where its mechanic shines (a crowd, a line, a boss). Balance.md section 3's
  "power follows price" then holds for the Common and Uncommon guns only. The other ways out: raise the next tier's
  starters (a whole-run rebalance, Balance.md section 9) or put fewer specials in tiers 2 and 3.
- **How long a tier is held.** A run holds tier 1 for waves 1 to 3 (under a minute of shooting), tier 2 for 4 to 9,
  tier 3 for 10 to 16 (the first boss), and tier 4 from 17 to the end (Balance.md section 9). A special of tier 1 is a
  minute's show, so its Gems stay low; the big showpieces earn their price in tiers 3 and 4.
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
  move every few seconds feels less special than the guns below it. A Mythic may add a big move on top.
- **One button.** A phone has one fire button, held or locked for auto-fire, and no room for a second (the mobile
  controls rule). So no hold to charge and no right-click move: a player holds to keep shooting, not for a better
  shot. A weapon's big move comes on its own (every Nth shot, or a cooldown that throws it as the next shot).
- **Names are plain words a kid reads at a glance** (CLAUDE.md, Data): Spatula, Ice Hammer, Fireball.

## 3. The roster

The user's picks say (picked). "Fits today" means the gun's data can already do it (`TGun`: `Pellets`, `SpreadDeg`,
`SplashRadius`, `Pierce`, `HitRadius`, `Knockback`); everything else is a piece from section 4.

### Tier 1 (pistols, waves 1-3)

| Rarity | Name | What it does | Model | Needs |
| --- | --- | --- | --- | --- |
| Rare | **Multi Pistol** (picked) | three flintlock barrels fanned out: one pull fires three balls in a fan, a pistol that shoots like a small shotgun | ours, built in the BlockyGunz kit (`GunSources/MultiPistol`, Models.md section 21); the voxelspawns `vs_pistol_multi` it replaced did not go with the pack | in the game (`Pellets` 3, a flat fan) |
| Epic | **Fireball** | a ball of fire held in the open palm, pushed out like a cast: it flies straight and bursts on the first body, throwing what it kills out burning, and a new one grows in the palm | ours, a cut cube of fire with its flames twirling round it built in the BlockyGunz kit (`GunSources/Fireball`, Models.md section 30). It was the Fire Book (`magicbook`) | **in the game, 2026-12-03** (Models.md 30, VFX.md 56, Viewmodel.md 13, Balance.md section 3: 1.15, 34 to the body it bursts in and the splash's share within 6 studs every 0.8 s, 1,500 Gems): `TGun.Spell` "Fireball" (`WeaponService/Spells/Fireball` on `FireballCore`), Hold "Cast" (`FireballController`, `fireballMotion`). Its templates wait for `fireball_effects.luau` to be pasted into both places; silent until its sound round |
| Epic | **Flare Gun** (picked 2026-12-06; **moved to tier 1 the same day**, a second Epic beside the Fireball, **free for Roblox Plus members**) | a big glowing flare shot at what you aim at: it sticks in the body it hits and sets it burning, and the fire travels: it **catches** every body pressed against a burning one and **leaps** to the nearest body when a burning one dies (or the flare kills it), always the same fire with the time it has left, so it ends when the first one would. Built first as tier 3's Epic, the Poison Flask's free twin; the user moved it: a flare pistol after the Grenade Launcher read as a downgrade, and "it's good for the tier 1" (a weapon goes in the tier its kind belongs to: tier 1 is the pistols). **Plus** (the user, 2026-12-06, after Survive a Million Monkeys' Snowmaker, a tier 1 Epic marked PLUS EXCLUSIVE, "members get it free"): never sold for Gems; a Roblox Plus member claims it for free, and everybody else sees GET PLUS where its price would be. Beside the Fireball: the Fireball bursts where it lands, the flare burns one body and the fire walks on through the crowd. Not the Fireball's burning kills (a look on a splash), the Hand Crossbow's stuck bolts (they blow), the Lightning Staff's chain (instant jumps, not a fire walking through a crowd) or the Flamethrower's cone | ours, built in the BlockyGunz kit (`GunSources/FlareGun`, Models.md section 56): a short fat orange barrel, really hollow, a belled brass lip, hinged on a pin under it; the flare a fat shell seated in it; a black hammer, a brass guard, a bird's-head grip with a lanyard ring, our skull on the frame | **in the game, 2026-12-06** (Models.md 56, VFX.md 75, Animations.md 43, Viewmodel.md 23, Balance.md section 3: 4.39, not balanced yet, 80 a flare every 0.55 s flying at 150, a burn of 0.9 of it a second for 3 s, Catch 5.5 and Spread 16 studs, 239 a second into a boss, 10,000 Gems): a flying shot with no blast that sticks (WeaponService's `land`), a weapon's own `TGun.Marks` Burn with `Catch` and `Spread` (DebuffsService: lit before the blow, caught each tick, passed on death, each told as a `DebuffBurst` of Burn), the barrel, shell and ring posed by `flareAction`, drawn by `flareFx`. Its templates are in the Game, Lobby and AFK places, saved. The range deals the flare's hit only (no burn), as it deals the axe without its rage. Its sounds shipped 2026-12-06 (Sounds.md, "The Flare Gun": the shot, its cycle, the flight, the thunk, the burn, the fire's leaps, ignites and flames) |. **In tier 1, free for Plus, 2026-12-06**: `Tier` 1, `IsPlus` (TData: never sold for Gems, a day's prize, featured or in a bundle; its Price 1,600 only its worth and its levels' costs), Damage 20 every 0.55 s, a burn of 0.7 a second for 2 s, Catch 3 and Spread 8: 1.24 between the Fireball's 1.15 and the Hand Crossbow's 1.40, 55 into a boss (Balance.md section 3). Membership is `Player.HasRobloxSubscription` (Roblox's Plus property; `MembershipType` still says Premium for a Plus member and is deprecated), sent to the client as `Shop.Plus` (ShopService); the prompt is `MarketplaceService:PromptRobloxSubscriptionPurchase(player)`, asked by the client (`Shop.GetPlus`) and opened by the server, its close `PromptRobloxSubscriptionPurchaseFinished`. A member claims it (`Loadout.Claim`, LoadoutService) and **keeps it for good** (decided here; the user may want it only while a member). The weapons screen's card wears PLUS (Roblox's own mark, U+E003 of its emoji font, drawn flat into the icon atlas as Robux is), its bottom slab GET ROBLOX PLUS (a member's CLAIM FREE), which opens the Plus card (ShopController's offer card, UI.md "The offer card"). The lobby stand with a VIEW prompt is not built
| Mythic | **Potion Flask** (the Witch's; **moved here from tier 3, 2026-12-08**, Epic; **the tier's second Mythic and renamed from the Poison Flask, 2026-12-09**: every class bundle's weapon is its tier's Mythic, and the tier had three Epics) | **since 2026-12-09** each throw is one of five potions from a shuffled bag (poison, frost, fire, shock, curse: each lays its debuff from its break and its puddle, the flask in the hand and its tag already the next one's), every 8th the big potion, bigger in the hand, breaking wider and laying its debuff strongest (FlaskCore; Balance.md section 3, "The Potion Flask"; VFX.md 53). Before that: a flask of poison tossed by hand: it breaks where it lands and leaves a puddle for some seconds, and whatever walks through it melts. A body in two puddles takes one puddle's damage, so flasks piled on one spot do not stack. Its toss is flatter and quicker than the Grenade Launcher's lob. Beside the Fireball: both leave the hand, the Fireball pushed straight and bursting on a body, the flask tossed and leaving its puddle | ours, a round-bellied flask built in the BlockyGunz kit (`GunSources/PoisonFlask`, Models.md section 27). It was the Poison Book (`magicbook2`) | **in the game in tier 3 since 2026-12-02** (Models.md 27, VFX.md 53, Balance.md section 3: 4.60 there, 110 a break and 18 a tick every 0.25 s in a 9 stud puddle for 4 s, 10,000 Gems). **Moved 2026-12-08** (Balance.md section 3: 1.33 between the Flare Gun's 1.24 and the Hand Crossbow's 1.40, 21 a break and 3 a tick every 0.25 s in a 5 stud puddle for 3 s, a throw every 0.8 s, 41 a second into a boss, 1,650 as its worth): `Tier` 1, `Bundle` "Witch", in the Starter Pack beside the Revolver (`ShopCore`: its contents and description; the receipt's rows checked offline, `Assets/ui/shop/preview/receipt_starterpack_flask.png`). Its puddle had to shrink, not only its damage: at a quarter of the damage in the 9 stud puddle it still scored 2.9. The Fireball (1.15), its Gems twin, stays the plainer (a burst, no puddle). Its model moved to `Mythic/` with its five looks (Models.md 27, "Five potions, one mesh"). **The potions, 2026-12-09**: 12 a break and 1.6 a tick (1.44, 70 into a boss, 2,100 as its worth); played in the lobby's range (each throw's look in the hand matched the colour of the puddle it left, the 8th grown 1.45 times, no errors), not in a match. Their sounds are the poison's for now (`ReadyBig` and `BreakBig` are played and silent until the bank has them). **Each potion is its own damage kind** (the user, 2026-12-09: `FlaskCore.KINDS`, frost Ice, fire Fire, shock Lightning, curse Arcane, poison Poison; `FlaskCore.ShotRecord` picks the throw's record before the holder's passives shape it, in WeaponService and the range), so a piece favouring a kind boosts that potion's throws only (the Queen's Fangs' +15% Poison and the Phylactery's +10% Arcane are the only two today). **On the weapons screen it is a rainbow** (the user, 2026-12-09: "multicolor with all the colors it has"): the model's look at rest is `BodyMix`, the five potions layered in bands with a star on its tag, which every picture, the back gun and the shop draw; in the armoury it shows that and each potion in turn, lit, hopping into the next in a burst of its colour (`armoury`'s looks, for any gun with `Body` twins). In the hand it is always the next throw's potion. Potion Toss and the flask's "Throw" hold both throw from the Witch's hands: check they come from different hands |
| Legendary | **Hand Crossbow** (picked) | a self-loading pistol crossbow: each bolt flies straight and sticks in what it hits, and a moment after the first bolt went into a body every bolt in it (up to four) blows as one, wider for each (a delayed hit that stacks: hold on one body for a big blast, or spread the bolts). The fuse beats faster and its reach is drawn on the floor on each beat; a body killed meanwhile drops its bolts, which still blow. It took the Star's place (the user, 2026-12-03: "the hand crossbow model that is for the tier 1 rarity legendary") | ours, a pistol crossbow built in the BlockyGunz kit from the user's three pictures (`GunSources/HandCrossbow`, Models.md section 35): swept limbs, a string of one length, a cocking lever, a magazine whose next bolts show | **in the game, 2026-12-03** (Models.md 35, VFX.md 61, Animations.md 28, Viewmodel.md 19, Balance.md section 3: 1.40, a bolt of 12 every 0.5 s and 15 a bolt in its blow 1.55 s after the first, 3.5 studs and 1.5 more a bolt up to 4 (8 studs), 1,750 Gems): `TGun.Stick` (WeaponService's and RangeService's stuck bolts on `CrossbowCore`), Hold "Pistol", its pieces posed by `crossbowAction`, drawn by `boltFx`. Its templates (`crossbow_effects.luau`) are in both places' Studios, unsaved; silent until its sound round |
| Mythic | **Spatula** (picked) | swung in one hand, forehand and backhand in turn: each smack meets the nearest body in front (the gold wave it throws goes out to 12 studs), and a body it kills is batted off low and fast, a ragdoll trailing sparks, bowling over the bodies it flies through (each it kills batted on in turn). Every 8th swing is the flip: a giant gold ghost of the spatula scoops the nearest 6 in a wide sector and throws them high, each landing in a golden burst. The reference's own sparks pop round it at rest, and its three slots fill with light as the flip charges (the Eye Book's cube, on the model). A crescent of air sweeps out to the swing's exact reach with an arc on the floor where its damage stops. At the range the dummies are batted and bowled too | ours, a gold grill turner built in the BlockyGunz kit (`GunSources/Spatula`, Models.md section 26); the Tugkandeman `the_spatula` was its reference | **in the game, 2026-12-02** (Models.md 26, VFX.md 52, Balance.md section 3: 1.43, 34 a smack every 0.6 s, 2,000 Gems): `TGun.Spell` "Smack" (`WeaponService/Spells/Smack` on `SpatulaCore`), Hold "Melee" (`SpatulaController`, `spatulaMotion`), the corpses' flights through `launches`. Its templates wait for `spatula_effects.luau` to be pasted; silent until its sound round |

### Tier 2 (shotguns and SMGs, waves 4-9)

| Rarity | Name | What it does | Model | Needs |
| --- | --- | --- | --- | --- |
| Rare | **Auto Shotgun** | a shotgun that fires as fast as you click: the Pump Shotgun's eight pellets three times a second | ours, a magazine-fed shotgun on the AK's pattern built in the BlockyGunz kit (`GunSources/AutoShotgun`, Models.md section 25; `gold_vepr_12` was its reference for the parts) | **in the game, 2026-12-01** (Models.md 25, VFX.md 49): its own kit, `AutoShotgunFx`, in the shotgun's pink (the brake's blast fanning out of both sides, a red shell out of the port). Its templates wait for `gun_effects_5.luau` to be pasted; silent until its sound round |
| Epic | **Whip** (picked) | a long thin crack down the aim, hardest at the tip, where a spark pops so the sweet spot shows: it rewards keeping your distance, the Spatula's opposite. The lash reaches to where you aim (5 to 24.7 studs, its blow 1.4 / 1.3 times as far) and its cracker snaps what is there, harder the further out it lands; the lash stings what it crosses on its way. In the slot that was left open (the Ice Hammer that was here went to tier 4) | ours, a bullwhip carried coiled, built in the BlockyGunz kit (`GunSources/Whip`, Models.md section 34), its lash one skinned mesh on 19 bones | **in the game, 2026-12-03** (Models.md 34, VFX.md 60, Animations.md 27, Viewmodel.md 18, Balance.md section 3: 2.74, 61 a crack every 0.45 s, the sweet spot 4 studs round the lash's last 7, 85% at 5 studs to all of it at 19, half to what the lash crosses, 3,800 Gems): `TGun.Spell` "Crack" (`WeaponService/Spells/Crack` on `WhipCore`), Hold "Whip" (`WhipController`, `whipMotion`, `whipLash`: the lash's bones turned every frame). Its own hold, not "Melee": a Poser is one a hold, and the Spatula's is "Melee". Its templates wait for `whip_effects.luau` to be pasted into both places; silent until its sound round |
| Legendary | **Boombox** (picked) | every shot is one beat: a ring of sound pulses out around you, with no aim, and the bodies it catches bob to the beat and slow for a moment (a slow, not a hold: section 2). Every 4th beat is the bass drop, a bigger and harder ring. Carried on the shoulder, its speaker cones pumping on each beat. Around you and a slow, where the Electric Guitar is aimed and shoves; the two music weapons sit in different tiers | ours, a cassette boombox with a skull bass radiator on each end, built in the BlockyGunz kit (`GunSources/Boombox`, Models.md section 32). Its cones, its two end radiators and its antenna are pieces of their own, and three bars and three cells on it are the bass drop's charge | **in the game, 2026-12-03** (Models.md 32, VFX.md 57, Animations.md 24, Viewmodel.md 15, Balance.md section 3: 2.77, 13 a beat every 0.5 s within 10 studs drawn (1.5 more dealt), the drop 2.5 times within 16 and a shove of 6, a boss 3.45 times, 4,200 Gems): `TGun.Spell` "Beat" (`WeaponService/Spells/Beat` on `BoomboxCore`), the slow (`EnemyMovementService.Slow`), Hold "Shoulder" (`BoomboxController`, `boomboxMotion`). Its templates are in the Lobby's Studio unsaved and wait for `boombox_effects.luau` to be pasted into the Game place; silent until its sound round |
| Mythic | **Dice Cup** (picked) | each shot shakes the cup and slams it forward: two big dice spill out and tumble into the crowd, hitting whatever they roll through, and where each stops it blows by its face (a 1 pops, a 6 booms). Doubles fuse the two into one giant gold die that drops and crushes the spot. A cup, not a die in the hand: a bare throw felt lame (the user, 2026-12-03), so the shake and the numbers coming up are the show. Scored on the average roll, and a 1 must still feel fine. The other way it could go: two glowing dice juggled round the hand, each showing its number as it leaves | ours, a black leather cup with a gold rim, red felt inside and its two dice in the mouth, built in the BlockyGunz kit (`GunSources/DiceCup`, Models.md section 31) | **in the game, 2026-12-03** (Models.md 31, VFX.md 58, Animations.md 25, Viewmodel.md 16, Balance.md section 3: 2.83, 31 a blow by its face (0.55 a 1 to 1.55 a 6, a square 2.25 to 6.75 studs from its middle to a side) and 30% to each body a die rolls through, every 0.8 s, 4,500 Gems; every sixth throw lucky: golden dice, each the best of three rolls; every 36th the mega throw, three golden dice each the best of nine; fused sixes the jackpot; its luck shown building on the cup as green pips and gems): `TGun.Spell` "Dice" (`WeaponService/Spells/Dice` on `DiceCore`: the whole throw worked out from the head, the aim and the shot's seed on every side), Hold "Cup" (`DiceController`, `diceMotion`), drawn by `diceFx`. Its templates wait for `dice_effects.luau` to be pasted into both places. Its sounds shipped 2026-12-03 (Sounds.md, "The Dice Cup"; the idle clatter silent) |
| Mythic | **Frog Launcher** (picked 2026-12-08, the Mandrake bundle's) | a fat bog toad sits in a launcher of hollow log. **Every shot** it leaps out on an arc onto the body the smart aim picks (`AreaAimCore`: a landing bursts), squashes it and throws a splash of bog water onto the bodies round it, then **hops on**: each hop a short arc seen travelling, onto a body it has not landed on, further from its shooter (about 10 studs on and 60 degrees either side of the way it came, proposed), four landings in all, then a last hop into the floor with a plop, gone as the next toad climbs into the launcher. What a landing kills is slammed flat onto the floor. **Every 6th shot is the giant bullfrog** (seen sitting in the launcher while it is next, as the black shark is): heavier and slower, its landings slams that shove the survivors out and throw what they kill high. Its charge is shown on the launcher (picked with the model). With no other body in a hop's reach it lands on the same one again, so a boss takes every landing (proposed). **Its score**: the Dice Cup (2.83), its Gems twin, has to stay the plainer and the Assault Rifle (2.85) is the next starter, so it scores level with the cup, about 2.84, as the Boulder sits 0.01 over the Electric Guitar, at least the Double Barrel's 127 into a boss, its worth about 5,000 (Balance.md section 3, "Planned"). Its edge over the cup is the show, and the cup's lucky throws, mega throws and jackpots are a lot to beat. Not the Lightning Staff's chain (tier 3: instant jumps, no flight), the Skull Staff's skulls (tier 4: homing flights biting whatever is nearest), the Dice Cup's dice (rolled along the floor) or the Grenade Launcher's bounce (once, off the arena): the toad lands on bodies from above, a splash each, always deeper into the crowd. Best in a knot (Big Bite's) | ours, built in the BlockyGunz kit (`GunSources/FrogLauncher`, Models.md section 74; **modelled 2026-12-08, baked, uploaded and in the game 2026-12-09 (FrogCore, Spells/Frog, FrogController, frogFx, frogAction; VFX.md 83, Animations.md 51), its sounds shipped 2026-12-09 (Sounds.md, "The Frog Launcher"), not yet seen by the user**; no concept was picked: the image tool was down, the prompts are kept in its `concepts/`): a hollow mossy log on the shoulder, its front cut down to a dish of bog water the toad sits in, a magenta toadstool on a stalk behind it as the ram, five little toadstools along the log's top as the bullfrog's charge, the next toad's eyes in a knot hole at the back; the giant bullfrog is the class's plum (a second texture on the same meshes). The toad that flies is its own model (`GunSources/LeapFrog`, 268 triangles against a zombie's 500, two or three out a player) | a hop from body to body (section 4), each hop on the lob's arc (`GunsCore.Lob`), splash on each landing, the giant's throw through `launches`; `TGun.Spell` "Frog", the hops planned by the server from its bodies and told to every client, as the Skull Staff's hunts are (`Weapons.Skulled`); its hold still to pick (the model's grips fit the Cannon's carry on a stand-in; it needs its own first-person numbers so the toad shows, Models.md 74); `Bundle` "BogMonster" (the Mandrake's bundle is not in `ShopCore` yet). Proposed numbers to start the tool from: a shot every 0.7 s, the splash half the squash within 5 studs, hops of 0.25 s |

### Tier 3 (rifles, waves 10-16, the first boss)

| Rarity | Name | What it does | Model | Needs |
| --- | --- | --- | --- | --- |
| Rare | **Grenade Launcher** | grenades lobbed in an arc onto the aim: a body stops one and it blows, anything else bounces it once and it blows on the next touch or 0.4 s later | ours, a six-shot drum launcher built in the BlockyGunz kit (`GunSources/GrenadeLauncher`, Models.md section 24; `gold_m79` was its reference for the barrel, sight and stock) | **in the game, 2026-12-01** (Models.md 24, VFX.md 48): a lob (`TGun.Lob`, traced by `GunsCore.Lob` on every side), the rocket's flight and blast; the drum turns a sixth a shot (gunAction's `Cylinder`). Its templates wait for `gun_effects_4.luau` to be pasted; silent until its sound round |
| Epic | ~~Poison Flask~~ | **moved to tier 1 (2026-12-08)**: its row there. Its row here as it was: a flask of poison tossed by hand: it breaks where it lands and leaves a puddle for some seconds, and whatever walks through it melts. A body in two puddles takes one puddle's damage, so flasks piled on one spot do not stack. Its toss is flatter and quicker than the Grenade Launcher's lob, so the tier's two lobs read apart | ours, a round-bellied flask built in the BlockyGunz kit (`GunSources/PoisonFlask`, Models.md section 27). It was the Poison Book (`magicbook2`) | **in the game, 2026-12-02** (Models.md 27, VFX.md 53, Balance.md section 3: 4.60, 110 a break and 18 a tick every 0.25 s in a 9 stud puddle for 4 s, 10,000 Gems): `TGun.Spell` "Flask" (`WeaponService/Spells/Flask` on `FlaskCore`), Hold "Throw" (`FlaskController`, `flaskMotion`), its flight on the lob (`TGun.Lob` with no Bounce). Its templates wait for `flask_effects.luau` to be pasted into the Game place (the Lobby's are in, unsaved); silent until its sound round. **To the Witch (the user, 2026-12-06)**: no longer sold for Gems, `Bundle` set. **Its free twin is the Freeze Ray** (PlanEquipment.md section 7; the Flare Gun, built as the twin first, went to tier 1). **Its packs (the user, 2026-12-09)**: a Witch Bundle of her own in FEATURED (the flask, the Witch Hat and 2,000 Gems, 699 R$; its pass 2113485430 and gift 3741946964 created 2026-12-09) and the Starter Pack, which held all of it and more for far less (the way in) until the user's turn the same day: the Witch Bundle is the only way to the flask and broom, and the Starter Pack is a head start with nothing a bundle sells (Revolver, 6,000 Gems, 3 spins, 3 brews, an outfit slot, 99 R$; `ShopCore`). Potion Toss and the flask's "Throw" hold both throw from her hands: check they come from different hands |
| Epic | **Freeze Ray** (picked 2026-12-06, the Poison Flask's free twin; since the flask went to tier 1 on 2026-12-08, the tier's one Epic, a twin of nothing) | a chunky ray rifle: each shot charges, then booms out a thick ray of frost that goes through everything on its line and chills it. A body slows as the chill builds (to half its speed, a slow, never a hold: section 2), chilled through it takes more from every blow for a moment, and one killed then shatters into ice that hits the bodies round it. A rifle tier gun that reads as a step up from the Grenade Launcher, with a trick plainer than the flask's puddle (a twin is never the better buy). Not the Lightning Staff's chain (a shatter happens once, on a kill, round the body), the Electric Guitar's cone or the Grenade Launcher's blast | ours, to build in the BlockyGunz kit: a chunky ray rifle in ice blue and white, a frost crystal or coil at the muzzle, held in the Rifle hold | **in the game, 2026-12-07** (Models.md 65, VFX.md 79, Viewmodel.md 24, Balance.md section 3: 4.62, a ray a second charged 0.7 s, 230 through up to 8 bodies, Strength 0.5 so the second ray freezes, 253 a second into a boss, 10,000 Gems): a hitscan shot with `TGun.Marks` Chill, Pierce 8 and `TGun.Charge`, Hold "Rifle", drawn by `Client/Utils/freezeFx`. The user on its first two looks (2026-12-07): "it's more like freeze projectiles", then "too much firerate to be a ray ... it loads up the ray like for 0.6s or more and then BOOM and it's more thicker". As a shot that flies (`ProjectileSpeed`) and stops in its first body it scored 2.81: every tier 3 rifle pierces. A body chilled through now walks at half its speed while brittle (`DebuffsService`). Silent until its sound round. The Ice Hammer (tier 4's open Epic) freezes and shatters too: it goes back to section 5 or takes another trick |
| Legendary | **Lightning Staff** (picked) | every bolt jumps on to 4 more bodies near the one it hits, and every 6th cast calls a thunder strike down from the sky where the bolt stopped (the reference pack's own move); held upright like a staff, its charge a cube of light growing among its crystals | ours, the `awakened_mage_runestaff` (SamusDev) remade part by part in the BlockyGunz kit (`GunSources/LightningStaff`, Models.md section 28) | **in the game, 2026-12-02** (Models.md 28, VFX.md 54, Animations.md 23, Viewmodel.md 12, Balance.md section 3: 4.65, 95 every 0.5 s, 4 jumps at 60% within 13 studs, the strike 250% within 10, 12,000 Gems): `TGun.Chain` and `TGun.Strike` on the server (WeaponService, RangeService), Hold "Staff" posed by `StaffController`, drawn by `lightningFx` in the pack's violet. Its 24 bolt pictures are uploaded; its templates (`lightning_effects.luau`) are in the Lobby's Studio unsaved and wait to be pasted into the Game place; silent until its sound round |
| Mythic | **Electric Guitar** (picked) | every strum sends a crackling wave of sound in a cone down the aim that hits everything in it and shoves it back a little, sparks flying off the strings. Every 8th strum is the pyro: an arc of fire rolls out over the same cone behind the wave, jets of fire bursting up row by row across it, a concert's stage show (an arc, not a line: the user's, 2026-12-03). Electric in its look only: it does not chain, which is the Lightning Staff's. Slung across the body, the strumming hand moving on each shot. The music theme with the Boombox (tier 2) | ours, a black metal star guitar with yellow bevels built in the BlockyGunz kit (`GunSources/ElectricGuitar`, the star shape, not the warlock: Models.md section 33). Its strings are a piece of their own and its seven inlays the pyro's charge | **in the game, 2026-12-03** (Models.md 33, VFX.md 59, Animations.md 26, Viewmodel.md 17, Balance.md section 3: 4.71, 34 a strum every 0.44 s in a 28 stud cone 40 degrees either way, a shove of 2, the pyro's arc of fire 5 times and a shove of 9, 304 a second into a boss, 14,000 Gems): `TGun.Spell` "Strum" (`WeaponService/Spells/Strum` on `GuitarCore`), Hold "Guitar" (`GuitarController`, `guitarMotion`), drawn by `guitarFx`. Its templates wait for `guitar_effects.luau` to be pasted into both places; silent until its sound round |
| Mythic | **Boulder** (picked, the Gargoyle bundle's, 2026-12-07: the user's design) | earth control: a rock forms over the open palm, floating above it, little debris orbiting round it, and is thrown down the aim. **Every throw's rock is bigger than the last** up to the 8th, a boulder, then the next starts again from the tiny one; the debris going round it grows with it, so the boulder is seen coming. **Each rock that lands on a body bursts into little rocks** that hurt the bodies near it. **A timed press**: pressing fire at the right moment as the rock starts forming makes it form faster and bigger, and it is thrown at once. **Proposed, open:** the bigger the rock, the more bodies it ploughs through before it bursts (rock 1 bursts on the first, the boulder flattens a lane and bursts at a wall or the end of its reach). **The timed press, to settle as it is built:** only the first press after a rock starts forming counts, and one too early cracks the rock (no bonus, thrown at the plain time), so mashing never wins; the window is shown on the rock itself (a ring of debris closing on it, flashing as it snaps shut) with a reward of its own on a hit (a flash, a sound, a kick of the camera); a held or locked trigger throws on the plain rhythm and never gets it; the server judges the press from when it began the rock and the player's ping, never the client's word. Scored under the Starter Minigun (4.70) with every press timed, so the plain rhythm scores lower (about 4.2; first guesses: the bonus forms about 40% faster and about 25% bigger). Not a rock left standing as a wall (Stone Ward's) or shards thrown from standing stone (Shatter's): the class already has both | ours, to build in the BlockyGunz kit, to the concept the user picked (2026-12-07: `Boulder/concepts/crystal_core/raw_2`, held as `held/raw_2`): a shattered rock with glowing amber seams, broken open underneath onto amber crystals, debris falling from the break ("The Boulder: what to build" below) | `TGun.Spell` "Boulder" with the Fireball's hold ("Cast", `FireballController`'s way) and its flight and burst on the first body; new: a size that grows a throw and resets after the 8th (a count on every side, as the Spatula's flip and the Guitar's pyro count), the timed press (nothing in the game has one), and the burst into little rocks. `Bundle` "Gargoyle", its worth near the Electric Guitar's 14,000 |

### Tier 4 (heavy, wave 17 to the end, two bosses)

| Rarity | Name | What it does | Model | Needs |
| --- | --- | --- | --- | --- |
| Rare | **Rocket Launcher** | rockets you watch fly, one a second, that burst in a 25 stud blast, throwing what they kill out of it and shoving the rest | ours, an RPG-7 built in the BlockyGunz kit (`GunSources/RocketLauncher`, Models.md section 23; `gold_rpg_7` was its reference for the parts) | **in the game, 2026-12-01** (Models.md 23, VFX.md 47): a shot that flies (`TGun.ProjectileSpeed`, dealt when it lands), splash, a shove out of the blast; the next rocket is pushed in from the front (gunAction's `Rocket`). Its sounds shipped 2026-12-01 (launch, flight, blast, the next rocket seated: Sounds.md section 8); its templates wait for `gun_effects_3.luau` to be pasted. Since 2026-12-03 the daily rewards' week 1 day 7 and no other way (`TGun.IsDailyPrize`, Balance.md section 10) |
| Epic | **Harpoon Gun** (picked, the Arsenal Bundle's, 2026-12-05) | a heavy harpoon gun: the harpoon goes through every body on its line and carries the pile with it to the first wall or the end of its reach, where it slams the pile down, harder the more bodies are on it. The bodies keep coming after the drop (section 2: it moves them, never holds them). It takes the Laser Cannon's place in the Arsenal Bundle, which stays on Gems, so the bundle tops out at an Epic; on Gems as well, as the bundle's other guns are, so it needs no free twin. It is section 5's Spear Gun made a tier 4 gun | ours, built in the BlockyGunz kit (`GunSources/HarpoonGun`, Models.md section 55; modelled and uploaded 2026-12-06): a fat barrel through a reel of red line, a brass air tank under it, a teal housing with a gauge on top, a skeleton stock, and the harpoon out of the muzzle, its head two crossed blades. The Rifle hold, checked on a stand-in | **in the game, 2026-12-06** (Models.md 55, VFX.md 73, Animations.md 41, Viewmodel.md 21, Balance.md section 3: 6.44, 130 to every body on the line, the first 8 that live carried to the stop (a wall or the floor where the crosshair is, a boss, or 60 studs), flying 220 studs a second and dragging at 120 once it has met a body, the slam its Damage and 0.5 more a body within 11 studs and 1 more a body, a shove of 7, one harpoon out at a time (the next waits until it is home, about half a second at 25 studs), 579 a second into a boss, 18,500 Gems): `TGun.Spell` "Harpoon" (`WeaponService/Spells/Harpoon` on `HarpoonCore`, the carry `EnemyMovementService.Carry`), every client told the line's bodies (`Weapons.Harpooned`), Hold "Rifle", drawn by `HarpoonController`, `harpoonFx` and `harpoonAction` (its bodies on the shaft through `Bodies.Drive`). In the Arsenal Bundle in the Laser Cannon's place (`ShopCore`). Its templates are in both places, saved. Its sounds shipped 2026-12-06 (Sounds.md, the Harpoon Gun) |
| Epic | **Ice Hammer** (picked) | the slam sends out a ring of frost: bodies in it freeze over and shatter on the next hit. Frozen, a body still creeps on, or thaws after about a second (section 2: no hold). Moved here from tier 2 (the user, 2026-12-02), in the Summon Book's place. **Open (2026-12-05)**: the Harpoon Gun takes tier 4's Epic; the Ice Hammer stays beside it as a second Epic or goes back to section 5. Since 2026-12-06 the Freeze Ray (tier 3) chills and shatters: the Ice Hammer goes back to section 5 or takes another trick | `ice_hammer` (Tugkandeman) | the slam ring; freezing reuses foam's `Components.Brittle` |
| Legendary | **Laser Cannon** | a beam that stays on while the button is held: every body on its line, to its full range, burns while the beam touches it, so it is swept across the crowd. No charge (section 2: one button). On a boss the whole beam hits one body, so its damage a second there stays under the Eye Book's (about 950, Balance.md section 3) | ours, a shoulder cannon built in the BlockyGunz kit to the concept the user picked (`GunSources/LaserCannon`, Models.md section 29). It took the Doom Cannon's place (the user, 2026-12-02), whose hold to charge broke the one button and whose SamusDev licence is unconfirmed | **in the game, 2026-12-02** (Models.md 29, VFX.md 55, Balance.md section 3: 6.48, 54 a tick every 0.1 s down the whole line, 40% kept past each body, 594 a second into a boss, 21,000 Gems): `TGun.IsBeam` and `PierceKeep`, its own hold "Cannon", the crystal its own piece (`Crystal`). Its templates wait for `laser_effects.luau` to be pasted into the Game place (the Lobby's are in, unsaved). Its sounds are in (2026-12-03, `sounds/Review/LaserCannon`: the lighting, the held beam, the let-go, where it burns and its first touch) |
| Mythic | **Eye Book** (picked) | every shot is a small eye: where it lands it gathers the bodies within a few studs onto its point for about 0.3 s, then bursts (they keep coming, bunched up: its worth is the burst's, scored as splash). Every eighth shot, or on a cooldown, the eye opens all the way: the black hole, thrown as the next shot where you aim, drags the crowd in, then collapses and bursts; a body it pulled cannot be pulled again for a few seconds. The charge's growing cube is the cooldown shown on the book. No hold to charge (section 2). **On Gems from 2026-12-05**: the Lich bundle gives the Skull Staff instead, and the Eye Book is the free tier 4 Mythic every bundle Mythic of the tier needs (PlanEquipment.md section 7) | `magicbook1` / `magicbook1opened` (the eye is on the back cover) | a pull, a burst |
| Mythic | **Skull Staff** (picked, the Lich bundle's, 2026-12-05) | a staff topped with a horned skull, violet fire in its eyes, carried upright. **Every cast** the skull's jaw snaps open and three flaming skulls burst out in a fan, then each turns and flies after a body near the aim (seen travelling and steering, never a jump: a hunter is seen to travel), bites through it and turns on the nearest body it has not bitten, three bites a skull, each on a different body. **Every 6th cast is the Death's Head**: the staff's own skull lets out a giant one that flies slowly down the aim at chest height, its jaws chomping every body they close on, what it kills swallowed (a body pulled into the jaws instead of a ragdoll), and where it stops (a wall, the end of its reach) it bursts into a swarm of eight small skulls that hunt as the cast's do. The Death's Head's charge is shown on the staff (a candle in each of its horns lit a cast, or the eyes burning brighter). **At the Double Axe's level** (the user, 2026-12-05: "a powerful beast"; the axe was nerfed to 6.63 on 2026-12-06): scored to the axe's 6.63, the top of tier 4 beside it, near its 616 a second into a boss. The numbers, the method and the work are under the table ("The Skull Staff: what to build"). Arcane, so its kills fill the Phylactery's jar (its skulls kill all over the crowd round the Lich). Not the Lightning Staff's chain (a jump with no flight), the Eye Book's gather or the Laser Cannon's line (the Death's Head travels slowly and bites what it meets, a beam is instant); not bodies bursting where they die, which is Corpse Lance's and the Zombie's Spit | ours, **modelled 2026-12-06** (source, previews and the Blockbench tab only: not uploaded, not in the game; `GunSources/SkullStaff`, Models.md section 54): a horned block skull under the Lich's circlet on its own spine, three pairs of ribs caging a crystal that turns (`Spin`), the jaw a piece that opens 32 degrees (`Jaw`), in the crown's bone, iron, gold and violet. The Death's Head's charge is the spine's five discs, lit from the lowest up into the skull, read from behind where its holder is (neither candles nor the eyes). 9 studs long, carried on a leather grip 2.4 studs over its foot so it all but stands on the floor in the hand (the user's, 2026-12-06: its hold plants it by its foot, whatever body carries it), its jaw and fangs the giant skeleton's, its face on the side the Staff hold turns at the target | **in the game, 2026-12-06** (Models.md 54, VFX.md 74, Animations.md 42, Viewmodel.md 22, Balance.md section 3: 6.69, 112 a bite, a cast every 0.85 s, 604 a second into a boss, 27,000 Gems as its worth): `TGun.Spell` "Skulls" (`WeaponService/Spells/Skulls` and RangeService on `SkullStaffCore`: each hunt planned by the server from its bodies, the bites already coming counted, and told to every client, `Weapons.Skulled`; the Death's Head's line, `DeathsHead`, and its chomps, `Chomped`), Hold "Skull" (`SkullStaffController`, `skullStaffMotion`: its own, the Lightning Staff's jab tipped the wrong side at the crowd), drawn by `skullFx` (its skulls copies of a model of their own, the staff's head let loose: Models.md 58), what the Death's Head kills swallowed (`Client/Utils/swallows`, EnemiesController). `Bundle` "Lich" (`ShopCore`, the shop's hero card and its store icon). Its templates (`skull_effects.luau`) run into both places and saved. **Its sounds, 2026-12-06**: ten cues under `Sounds.Guns.SkullStaff` (two rounds, `Assets/sounds/Review/SkullStaff`, Sounds.md section 8), played by `Client/Utils/skullSounds` on `skullFx`'s hooks |
| Mythic | **Tornado Fist** (picked, sold alone in a pack of its own, 2026-12-05; **replaced by the Shark Launcher as the store's exclusive, 2026-12-07**: section 5) | a gauntlet on the right arm with a living tornado wound round the forearm from the elbow to the fist, spinning all the time round the closed fist (the user, 2026-12-05: a tornado arm or a little tornado in the hand, whichever looks best and most powerful; the arm is the storm, where a tornado in the palm would be carried as the Fireball is). **Every cast** is a punch forward: the tornado unwinds off the arm and a small one goes, and a new one winds up the arm from the wrist. It wanders down the aim at a walking pace for about 2 s, seen travelling: it sucks in the bodies along its path, whirls them up round it and throws them out of its sides (each body thrown within about half a second, and not picked up again for a moment: section 2, a move, never a hold), hurt on the way in and on the landing. **Every 6th cast is the giant tornado**: wider, longer, throwing harder and higher, what it kills flung far. A boss is not lifted: a tornado that meets one parks on it and grinds it, under the cap. Not the Eye Book's gather (to a point, then a burst), Bull Rush's carry or the Spatula's batted kills: it is the only thing that travels through the crowd lifting it. The giant tornado's charge is the arm's own: its storm grows thicker each cast and climbs to the shoulder on the 5th, and the 6th punch is thrown into the floor, the giant one rising where it lands. Its own Mythic beside the Double Axe and the Skull Staff, scored in the same band; the Eye Book is its free twin. Not a staff, so tier 4 has one staff, the Skull Staff (the user, 2026-12-05) | ours, to build in the BlockyGunz kit: a chunky gauntlet (plates, a glowing core at the wrist) with the tornado a mesh twister of its own round the forearm, spun as a piece (`Spin`-like, on its own Weld) and its wind streaks particles riding the Handle (`heldRide`). Its look is shown as mock-ups first (the twister's thickness and how far up the arm it reaches) | a travelling zone that pulls, whirls and throws (`EnemyMovementService.Push` the other way as the Eye Book's pull, a short carry round its middle, then the throw through `launches`); its own hold, a punch from the fist (`TGun.Spell`, posed in code as every self-posing tool is) |
| Mythic | **Shark Launcher** (the store's exclusive, in the Tornado Fist's place: section 5, 2026-12-07) | a launcher on the shoulder that punches a whole shark out over its ramp: it flies out of the tilted launcher a little up, growing as it flies (a far shot builds a bigger, harder-biting shark: the user's technique), biting and shoving aside every monster it flies through, and as its push runs out (it slows) it bends down in one smooth arc and dives nose first into the ground where the crosshair's bite does most (smart aim), its nose following the curve: the dive bites everything round it and its shockwave tosses the survivors into the air and out, what it kills thrown high, and it goes on under the ground and is gone. **Every 6th shot is the giant shark, black** (in the launcher too, while it is next): heavier, biting a wider swath, its dive much bigger and harder, swallowing what it kills. Its charge is the cylinder's five windows, lit one a shot. First built swimming under the floor and coming up biting; the user sent it back the same day ("it loses the shark element for the most part of the gun ... it goes out of the gun mostly in a horizontal push, and it looks pretty strange if it goes up or down in a snap"); then built landing, thrashing and bursting into spray ("it looks strange how when it finishes it just floats there ... when it has no more 'power' it does a smoothly arc (without being a snap) to the ground and goes under and that also does damage and a shockwave") | ours, `GunSources/SharkLauncher` (Models.md section 66): the war shark lying in a water channel with a ram behind its tail; the launcher's own shark leaves and the next comes up out of the water; 8.4 studs, the biggest gun of the tier (the user: "the shark should be big so the gun should be bigger with it") | **in the game, 2026-12-07** (Balance.md section 3: 7.21, the top of tier 4, 260 a bite 11 studs round at full size (0.6 to 1.3 of it as it grows over 40 studs of flight), 0.3 of it to what it flies through 3.2 studs either side, a shot every 0.5 s, 90 studs of reach, leaving at 115 studs a second and slowing to 60%, 615 a second into a boss, 30,000 Gems as its worth): `TGun.Spell` "Shark" (`SharkCore`, `WeaponService/Spells/Shark`, the range in `RangeService`), `Weapons.Sharked`, `Bundle` "Shark", sold as its own gamepass (`ShopCore`'s `SharkLauncher`, 799 R$ with 5,000 Gems, 2026-12-08: UI.md, the Shark Launcher's card) |

### The Skull Staff: what to build (2026-12-06)

**Built the same day** (its row above; Balance.md section 3 has the numbers it landed on, 6.69 and 604). Where it went
another way than the list below: the reaches had to be long (28 and 26 studs) and the skulls quick (80 studs a second)
to find a few bodies spread wide; a hunt counts the bites already on their way (`TPrey.Left`); `BOSS_SCALE` is 1, the
boss figure set by the cast rate instead; the server tells every client the plan rather than each side tracing it, so
the skulls are steered onto the bodies as each client draws them; its own hold, "Skull"; the Death's Head's charge is
the spine's discs, as the model has it. The list is kept as the method.

The design is its row above; this is the target, the method and the work, in order. The user's ask: even with the
Double Axe, which was nerfed the same day to make room (Balance.md section 3, "The Double Axe nerfed").

**The target.**

- **Score 6.63 to 6.70** in `tools/lune/guns.luau`: the axe's 6.63, no more than about 1% over it. Price 27,000 as
  its worth, the axe's. The tool lists guns of one price in the order it reads them and marks one that does not score
  over the gun before it, so if it lists after the axe it must score over 6.63.
- **About 616 a second into a boss**, the axe's, under the Eye Book's 933 and the cap (about 970: Balance.md section
  9, step 4). Nothing on it may grow past the cap in play, as the axe's rage did until the nerf.
- **Its own shape, not the axe's.** The axe kills 1.89 a second into 6 bodies and 12.8 to 13.1 into 45: a melee waits
  for the few and mows the thick. A hunter is the other way round: it finds the few, and its bites a second cap it in
  the thick. Aim near the Machine Gun's 4.07 into 6 bodies and 8 to 10 into 45 (the Eye Book's 10.0, the Rocket
  Launcher's 11.3). A mean of 6.66 is, for example, 7.0, 4.5, 6.5, 8.0 and 8.0 over the tool's five crowds (round 4 at
  20 alive, round 8 at 6, 20 and 45, round 12 at 45).

**One rule changed from the first design: a skull bites a body once.** It bites three bodies, each one it has not
bitten, and with only a boss in reach it bites the boss once and burns out. "Every skull goes into a boss, three bites
each" made a boss take nine bites a cast, far past the cap at any bite strong enough to kill a crowd body.

**What sets the numbers.**

- **A bite kills one body or it is wasted.** The tool's crowds are rounds 4, 8 and 12. Their bodies' health there:
  Basic 48, 68, 87; Fast 29, 41, 53; Exploding 72, 102, 132; AoE 144, 203, 262; Heavy 287, 406, 525 (and the bosses'
  bodies: Fossil Guard, Egg Sac, Spiderling). About 135 a bite kills every common body of every tool crowd in one.
  Past that, more damage moves the score little (the axe and the slow guns, Balance.md section 4); under it the score
  drops in a step.
- **Its crowd kills are capped by its bites a second**: every 6 casts, 5 casts of 3 skulls at 3 bites, then the Death's
  Head's chomps along its line and its 8 small skulls at 3 bites. Cast rate, skulls a cast and bites a skull are the
  knobs for the score. A skull's flight speed and turn cap cost the time a hunter takes to travel, which the tool
  counts: a skull seen travelling (the design's rule) is slower than a jump.
- **The boss figure** is, every 6 casts, 15 skull bites, the Death's Head's one chomp and 8 small skulls' bites, times
  the bite. At 135 a bite and a cast every 0.5 s that is about 1,100 a second, past the cap. So a bite on a boss is
  scaled down (a `BOSS_SCALE`, as the Electric Guitar's and the Boombox's are) to put it near 616. That keeps the
  crowd score and the boss figure apart, the thing the Dice Cup's tuning could not do (Balance.md section 3).

**The tools first** (Balance.md section 5), before any of the game's code:

1. A spell "Skulls" in `tools/lune/crowd.luau`, dealt as the server will deal it: each skull's flight steered at a
   capped turn, a bite as it reaches its body, its next body the nearest it has not bitten; the Death's Head's slow
   flight down the aim chomping what it closes on, its 8 skulls where it stops. A rule the tool models has to be one the
   game plays (Balance.md section 3).
2. A `bossDps` branch in `guns.luau` with the boss figure above.
3. Numbers tried with an overrides file until the score and the boss figure land on the target; then Balance.md section
   3 gets its paragraph and its place in the table.

**The game, piece by piece** (section 4: homing is the new piece; everything else is built):

1. **A Core** in `Shared/Core` (`SkullStaffCore`): its `Tune`, the steering and the pick of the next body, shared by
   the server, the clients and the tools. The Grasp of the Grave's `LichCore.GraspSteer` is the model for a flight
   steered at a capped turn. No engine object at load (the tools read it).
2. **The server's spell**, `WeaponService/Spells/Skulls` (a `TGunSpell`): it flies the skulls, deals the bites (one
   `DamageMultiple` a tick for all of them), and lets every client draw the same flights. Either every side traces
   them from the cast's seed and the server's bodies, or the server tells where they are as the Doomsday guards'
   moves are told (`DoomsdayGuardsMoved`): measure the bytes a second before picking.
3. **The range**: `RangeService` deals it on its dummies, as it deals every spell.
4. **The client**: a controller putting its caster in `WeaponController.SpellCasters.Skulls`; its effects in the
   Lich's violet over `lichFx`, the flaming skulls, the bites, the Death's Head and its burst; what the Death's Head
   kills swallowed through `Client/Utils/sinks`, as the Grasp's kills are pulled under; the Death's Head's charge shown
   on the staff (a candle in each horn lit a cast, or the eyes burning brighter: the user picks from mock-ups).
5. **The hold**: the Lightning Staff's "Staff" pose if it fits (a Poser is one a hold), else its own.
6. **The model**, ours in the BlockyGunz kit (Models.md sections 18 and 21): a staff topped with a horned skull in the
   Lich's violet, its jaw a piece of its own on a Weld with a `Pivot` (it snaps open each cast), a `Muzzle` at the jaw;
   its grips placed by running the hold code on a stand-in (Models.md section 23) and its winding checked
   (`check_winding.py`).
7. **Its data**, `Data/Weapons/SkullStaff.luau`: a new `EWeaponsIds` id, Tier 4, Rarity "Mythic", Price 27,000, `Bundle`
   "Lich", `Kinds` { "Arcane" } (its kills fill the Phylactery's jar), `Spell` "Skulls"; the weapons screen's ? lines
   for it (`WeaponsController/Specials`).
8. **The bundle**: `ShopCore`'s Lich bundle still gives the Eye Book, in its contents and its description; it gives the
   staff instead, and its store icons are drawn again over the staff (`Assets/ui/store/make.py`).
9. **Its sound round**: silent until then.

**Summons go to a class** (the user, 2026-12-02: "a summon thing would be better for a class"). The Summon Book's
spirit helpers (the old tome, `magicbook3`), flying at the nearest bodies and fighting for some seconds, become a class
ability: a `TAbilityKind` on each side, priced on the turret's growing climb since what it leaves keeps fighting
(Balance.md section 7).

### The Boulder: what to build (2026-12-07)

**Built and in the game, 2026-12-07** (the user: "Upload the boulder ... and make its vfx and animations ... the most
satisfying and juicier it can be"; round 2 the same day: "It should be floating above / forward the hand, not held
with the hand, it is constructed with like psychic powers just like an earth bender ... The construction of the
boulder should be slower and smoother and to balance it its destructive power should be bigger and stronger ... more
effects on 'creating' the boulder, some smoke some parts snapping in"). What was built, settling the open calls below:

- **The plough is in**: each throw goes through its stage's first bodies on its line (`BoulderCore.STAGES` Plough: none
  for throws 1 to 3, then 1, 1, 2, 3) and bursts in the next; the boulder (the 8th) flattens a lane to a wall, the floor
  or its Range. A boss stops every rock. A body gone through takes the throw's blow and is shoved off the line.
- **The eight sizes**: `BoulderSmall` for throws 1 to 3, `Boulder` for 4 to 8 (Models.md 67); the blow, burst reach,
  width and speed climb with them (`STAGES`: 0.6 to 1.55 of Damage, 0.6 to 1.4 of SplashRadius, 1.25 to 0.8 of the speed).
- **The timed press**: a window of 0.72 to 0.88 of the wait after a throw (the last stones snapping in), the first
  press that goes down while the rock forms judged (`BoulderCore.Judge`): inside it the rock bursts with light, its
  last stones rush in and it flies as it is whole, 0.15 s later (round 3, the user: "doing click right should also
  fire it when it finishes building it up"), 10% harder and 15% wider and bigger; the window's opening is a glint of
  rays on the rock and the rock beating bright until it shuts (round 3: "where I need to click?"); before it the rock cracks and waits for the plain rhythm; a held trigger or
  auto-fire never presses. The server judges from when it took the last throw (the ping falls out) with 0.1 s either
  side; the client draws the window on its own rock as a ring of debris closing on it, lit while a press is good.
- **The numbers** (round 2: a slower rock that hits harder): a throw every 1.6 s, Damage 430, SplashRadius 17.6,
  Knockback 4: every press timed 4.72, the plain rhythm 4.27 (Balance.md section 3).
- **Held by its power**: the rock floats over and ahead of the open hand on a spring of its own, lagging, bobbing and
  leaning, its debris in the gap; the throw a draw back and a push (Animations.md 48). Formed over the slower wait from
  stones torn out of the floor round its holder, with dust, amber drawn into its heart, the floor broken where stones
  tear out and every stone swirling round it before it snaps in (round 3; calmed in round 4; VFX.md 81). Round 5 (the
  user): the timed swell is smooth, a bigger rock glows brighter and is burnt darker, and first person holds it low on
  the right and bigger (Viewmodel.md 26). Its effects are the Gargoyle kit's (`GargoyleFx`): no new templates.
- Kinds `{ "Blast" }`; `Bundle` "Gargoyle" with no offer in `ShopCore` yet (step 8, open), so its weapons slab refuses
  as the Shark Launcher's does. Silent until its sound round (step 9).

The design is its row in tier 3; this is the look the user picked, what they said about it, and the work, in order.
**The models are built (2026-12-07, step 6; Models.md section 67)**, in Blockbench, not baked or uploaded: `Boulder`
(throws 4 to 8: 19 stones, a heart, seven crystals and debris, 600 triangles) and `BoulderSmall` (throws 1 to 3: 9
big stones, 232 triangles), a group a piece, and `STAGES`, a row a throw: its model, size, how far its seams open, how
long its crystals have grown, its debris and its glow (`preview/throws.png`). Nothing else is built.

**The concept** (`Assets/models/GunSources/Boulder/concepts/`, CONCEPTS.md has the prompts and references; the
contact sheet has every take). What the user asked for: one central boulder with little debris rocks below it, the
boulder broken underneath, which is where the debris comes from, like their picture of a floating stone platform
breaking into falling shards (`refs/3_floating_rock_ref.png`) but a real boulder, not a platform. **The rock is built
up out of pieces torn from the ground**, so the model itself is shattered: separate pieces fitted together, every join
a visible broken line. "The most satisfying and juiciest it can be." Of round 1's five looks (amber seams, dark seams,
torn ground, crystal core, held) the user picked:

- **`crystal_core/raw_2` is the model.** About 15 big angular stone pieces, each its own block of flat faces and cut
  corners (never a smooth sphere), in the Gargoyle's cool blue-grey stone with pixel-art texels (light #8A8F9E, mid
  #6B6F7E, dark #4A4D5A). Every join between two pieces is a glowing amber seam (#FFB020, hot yellow in the middle),
  the lines branching and meeting all over it. The top half is whole; underneath it is broken open, the lower pieces
  hanging loose and a little apart, and out of the heart between them a cluster of glowing amber crystals points down
  (tapered blocks, the middle one longest, like the Gargoyle's chest gem). Below it falls the debris: a few big stone
  chunks just under the break, then smaller stones and small amber crystal shards, the smallest at the bottom, the
  trail spreading a little as it falls. A small skull is carved into its front face (the weapons' mark, the Fireball's),
  dark, no glow. Amber, not the cyan of the user's picture: the Gargoyle's own glow (its eyes, chest gem and statue
  windows), so the weapon reads as its class's.
- **`held/raw_2` is how it is held and how big it is.** It floats over the open right palm of the raised arm, a little
  in front of the body; at the 8th throw (the boulder) it is about as big as the avatar's torso and head together, the
  debris trail falling past the hand, a few stones circling round it with amber arcs. The circling stones and the
  arcs are effects, not the model. The picture's hand has fingers; ours is R6's box hand on the Fireball's "Cast"
  hold.

**What follows from the picks, to settle as it is built.**

- **The pieces are the effect.** A rock forms from pieces torn out of the floor under the player, flying up and
  fitting together on their broken lines over the palm; a rock that lands bursts along the same lines into the little
  rocks the design deals. So the model is its pieces, each one movable, never one fused mesh; how they move (a part a
  piece on a Weld, or one skinned mesh with a bone a piece, Models.md section 57) is decided by what the forming and
  the burst cost, measured.
- **The seams glow because the core does**: the simplest build is a smaller amber core inside, seen through narrow
  gaps between the pieces, the crystals growing out of it. One glow level for the model (the emissive mask).
- **Eight sizes from one model**: the concept is the 8th. Smaller rocks are the same model scaled, or fewer of its
  pieces (rock 1 a handful, the boulder all of them, which shows the size climbing): try both on films and show them.
- **Budget**: one rock out a player at a time, but it bursts into pieces and every player of a full server may throw
  one: count its triangles against a zombie's 500 before modelling (the Skull Staff's rule for what flies).
- **Debris under the boulder** is part of the model while it floats (it hangs below the break and bobs with it), and
  flies off as part of the burst.

**The work, in order** (as the Skull Staff's):

1. **The numbers first** (Balance.md section 5): a spell "Boulder" in `tools/lune/crowd.luau` dealt as the server
   will (eight sizes, a burst into little rocks round the body it lands on, the proposed plough through bodies by
   size if it is kept), the timed press scored both ways (every press timed, the plain rhythm), and an overrides file
   in `guns.luau` until it lands under the Starter Minigun's 4.70 as its row says.
2. **A Core** (`Shared/Core/BoulderCore`): its `Tune`, the size of each throw, the timed press's window, shared by the
   server, the clients and the tools. No engine object at load.
3. **The server's spell**, `WeaponService/Spells/Boulder` (a `TGunSpell`): the throw count on every side, the timed
   press judged from the server's own start of the rock and the player's ping, the flight and the burst on the first
   body, one `DamageMultiple` a burst.
4. **The range**: `RangeService` deals it on its dummies, as every spell.
5. **The client**: a controller putting its caster in `WeaponController.SpellCasters.Boulder`, the Fireball's
   `FireballController` the model for the hold and the throw; its effects (`Client/Utils/boulderFx`): pieces torn from
   the floor and flying together, the circling stones and amber arcs of `held/raw_2`, the timed press's ring of debris
   closing on the rock, the flight, the burst along the seams, the floor broken where it lands (`brokenFloor`).
6. **The model**, ours in the BlockyGunz kit (Models.md sections 18, 21 and 30) from a generator
   (`Assets/models/GunSources/Boulder/make_boulder.py`), rendered beside `crystal_core/raw_2` from the same view before
   it is shown, its winding checked (`check_winding.py`).
7. **Its data**, `Data/Weapons/Boulder.luau`: a new `EWeaponsIds` id, Tier 3, Rarity "Mythic", its worth near the
   Electric Guitar's 14,000, `Bundle` "Gargoyle", `Spell` "Boulder", `Hold` "Cast", `Kinds` { "Blast" } unless an earth
   kind is added (open); the weapons screen's ? lines for it (`WeaponsController/Specials`).
8. **The bundle**: the Gargoyle has no bundle in `ShopCore` yet (PlanEquipment.md's table: open); the Boulder is its
   weapon when it is made.
9. **Its sound round**: silent until then.

## 4. What has to be built

Build a piece and the weapons on it come together. A weapon in brackets is one of section 5's ideas.

| Piece | Weapons | Reuses |
| --- | --- | --- |
| A melee swing (an arc in front, a swing clip, its hold) | Spatula, Ice Hammer, Whip (Magnet Hammer, Ghost Katana) | **built with the Spatula (2026-12-02)**: a `TGun.Spell` swung in code (Hold "Melee": `spatulaMotion`, posed by its controller in both views), the sector and its nearest bodies in `SpatulaCore`. A hammer or the whip is a new spell and motion on the same hold |
| A slam ring | Ice Hammer, Boombox (Magnet Hammer, Lava Hammer) | **the Boombox's built (2026-12-03)**: `WeaponService/Spells/Beat`, a front run out from the holder's feet (`BoomboxCore.Front`), each body taking the blow as it passes, on the holder's floor only (`HEIGHT`, not a footprint flood), drawn as Beams bent into a circle (`boomboxFx`). The Ice Hammer's can take the same front |
| A cone in front | Electric Guitar | **built with the Electric Guitar (2026-12-03)**: `GuitarCore.InCone` on the Spatula's sector, its wave run out from the holder's feet as the Boombox's ring is (`HitFront`, a GRACE past what is drawn), `EnemyMovementService.Push` for the shove |
| Floor jets across a cone | Electric Guitar's pyro | **built (2026-12-03; a line until round 2)**: an arc of fire dealt as the wave is (`GuitarCore.FireHitFront`), and `GuitarCore.Jets`, its picture, traced on every side with that side's cast: rows of jets across the cone, each on the floor under its place (so it climbs a stair or drops off a ledge), none past a wall. `TelegraphCore`'s footprint is the Game place's only, and the range needs it too |
| Dice rolled along the floor | Dice Cup (Bowling Ball) | **built with the Dice Cup (2026-12-03)**: `DiceCore.Throw`, a toss to a landing short of the aim, then a roll traced a stud at a time over the arena's floor (a step up, a drop, stopping at a wall), slowing to its stop; what it rolls through is hit once, on every side from the same seed |
| A short slow | Boombox | **built (2026-12-03)**: `EnemyMovementService.Slow` (a share of the walking speed for some seconds, `TTick.Slows` in `enemiesUpdate`; never a boss, the stronger slow kept) |
| A carry pose of its own | Electric Guitar (slung across the body), Boombox (on the shoulder), Dice Cup | posed in code, as the Spatula's and the flask's are (`ViewmodelController.Posers`); the Boombox's built (Hold "Shoulder", 2026-12-03), the Dice Cup's (Hold "Cup", 2026-12-03), the Electric Guitar's (Hold "Guitar", 2026-12-03: both arms on it) |
| A pull | Eye Book (Magnet Hammer) | `EnemyMovementService.Push`, the other way. A gather, not a hold (section 2), weighed by the body (a Heavy shuffles, a boss does not move), and a body held by the Eye Book's full hole cannot be held again for a few seconds. Its worth is measured in `tools/lune/run.luau`: the share of bodies that reach the player, against the Machine Gun's |
| A throw from the hand (its hold, a throw clip, a new one in the hand after each) | Fireball, Star, Poison Flask | the Eye Book's hold for a tool that poses itself (`ViewmodelController.Posers`); the flask's flight is the Grenade Launcher's lob. Each throws with its own motion: the Fireball pushed from the palm, the Star flicked overhand, the flask tossed. **Built with the Poison Flask (2026-12-02)**: Hold "Throw" posed in code (`flaskMotion`, `FlaskController`, `Posers.Throw`), the thing leaving the hand at a fixed release (`FlaskCore` RELEASE) so every side starts its flight together, and the next coming up from the hip |
| Ground zones (burning, poison) | Poison Flask (Flamethrower's fire, Lava Hammer, Meteor Staff) | **built with the Poison Flask (2026-12-02)**: `WeaponService/Spells/Flask`'s puddles, a disc on the floor under the break (`FlaskCore.Floor`, `Stands`) dealing on one beat so piled zones do not stack, its ticks staggering nothing (`DamageMultiple`'s `isTick`); drawn by `flaskFx` |
| Chain hits | Lightning Staff | **built (2026-12-02)**: `TGun.Chain` on any shot (WeaponService and RangeService), the order `GunsCore.ChainOrder`'s, the arcs `lightningFx`'s |
| Homing shots | Skull Staff (Star, Dragon Staff, Bee Gun) | a flight steered toward a body at a capped turn, seen travelling (the Grasp of the Grave's steering, `LichCore.GraspSteer`, is the model), every side tracing it from the same seed and the server's bodies |
| A bolt that sticks and blows later | Hand Crossbow | **built with the Hand Crossbow (2026-12-03)**: `TGun.Stick`, a shot that flies (`ProjectileSpeed`) and joins its shooter's stack in the body it stops in, the stack blowing `Fuse` after its first bolt (`CrossbowCore`); every client counts the same bolts (`boltFx`) |
| A beam | Laser Cannon (Laser Minigun) | **built with the Laser Cannon (2026-12-02)**: a stream of short ticks, each a plain shot down the whole line (`Pierce`, weakening by `PierceKeep`), that every client joins into one live beam (`TGun.IsBeam`, `Client/Utils/laserFx`); no new network event |
| Summons | none: a class's ability now (section 3), and the Dragon Staff's | `DefenseService`'s turret targeting |
| The book's hold | Eye Book | built with it; no other book is left on the roster |
| A carry along a line | Harpoon Gun | **built with the Harpoon Gun (2026-12-06)**: Bull Rush's `EnemyMovementService.Carry`, each body carried to its place on the shaft behind the tip (`HarpoonCore.SlotBack`), the flight dragging at 120 studs a second (a carried body moves up to enemiesUpdate's `CARRIED_SPEED_CAP`, 150, not a walk's 50); the stop is the first arena on the line (the crosshair's floor or a wall), not `WallAhead`'s |
| A hop from body to body (a flight that lands on a body, picks the next one further on and arcs again) | Frog Launcher | each hop the lob's arc (`GunsCore.Lob`), the bodies picked by the server and told to every client as the Skull Staff's hunts are, every side tracing the same arcs; splash on each landing |
| A travelling zone that lifts and throws | Tornado Fist | the Eye Book's pull, a short carry round its middle, and the throw through `launches` |
| A shot that grows a throw and starts again after the 8th | Boulder | the count of every-Nth moves (the Spatula's flip, the Guitar's pyro), read for a size instead of a move |
| A timed press (fire pressed at the right moment does more) | Boulder | new: judged by the server from its own start and the player's ping, as the hurt window is judged |
| A launch on the kill | Spatula | **built (2026-12-02)**: `Client/Utils/launches` hands EnemiesController the flight the server bowls along, and the ragdoll flies it under its own gravity |

## 5. More ideas

Not on the roster yet. Each says where it would fit and what it clashes with.

**With a model** (rendered in `more.png`):

| Name | Fits as | What it does | Model | Note |
| --- | --- | --- | --- | --- |
| Triple Pistol | tier 1 Rare | three barrels side by side, all firing straight | `vs_pistol_3` | the Multi Pistol's twin: one or the other |
| Spoon | tier 1 Mythic | a bonk that launches | `spoon_of_death` | the Spatula's twin, and a plainer model (seven blocks) |
| Moon Dagger | tier 2 Epic (the open slot) | thrown like a boomerang, cuts through the line out and again on the way back | `lunar_crescent_dagger` | a return flight |
| Poison Rifle | tier 3 Epic | shots leave poison puddles | `vs_rifle_alchemy` (animated) | the same as the Poison Flask: one or the other |
| Lava Hammer | tier 4 Epic | the slam cracks the floor into lava that burns whoever walks in | `molten_obsidian_hammer` (glows) | the slam ring plus a ground zone; tier 4's Epic is the Ice Hammer's now, a second hammer in the tier |
| Magnet Hammer | tier 2 or 4 | the swing pulls the crowd in toward you, then the slam blows it apart | `magnet_hammer` (animated, glows) | tier 2's Mythic until 2026-12-03 (the Dice Cup's now). Toward you keeps it apart from the Eye Book's gather, which is where you aim, but only just |
| Ghost Katana | tier 3 or 4 Mythic | each swing throws a slash of pink petals that cuts through everything in a wide line | `sakura_ghostkatana` (glows) | tier 3's Mythic until 2026-12-03 (the Electric Guitar's now), then the recommended free tier 4 Mythic until 2026-12-05 (the Eye Book is that now); mostly fits today on the melee swing (a big `Pierce` and `HitRadius`), the slash is the effect |

**With no model yet:**

| Name | Fits as | What it does | Note |
| --- | --- | --- | --- |
| Saw Launcher | tier 2 or 3 | saw blades that bounce between walls and bodies | ricochet is new. Offered as the Poison Flask's free twin and turned down as too strong for one (the user, 2026-12-06): a Legendary, a Mythic or a bundle's |
| Freeze Ray | tier 3 | a beam that slows, then freezes solid | **taken as tier 3's Epic** (2026-12-06), its shot take on the Chill: section 3 |
| Tesla Gun | tier 3 or 4 | an arc that sticks to one body and leaps to the next | the Lightning Staff's chain: **dropped** (the user, 2026-12-02: the Lightning Staff stays) |
| Chicken Gun or Rubber Duck Launcher | tier 1 or 2 | a meme gun whose ammo explodes with a squawk | splash fits today; its sound is the point |
| Railgun | tier 4 | one shot through the whole map, a hum before it fires | the Laser Cannon's lane: one or the other. A hum before it fires is a charge, which section 2's one button rules out |
| Dragon Staff | tier 4 Mythic | calls a small dragon that flies ahead breathing fire for a few seconds | summons and burning: summons are a class's now (section 3), so a class ability more than a weapon |
| Meteor Staff | tier 4 | calls a meteor down where you aim | close to the Orbital Cannon ultimate: make it smaller and often, or skip it |
| Laser Minigun | tier 4 | a beam that grows thicker the longer it is held | the Laser Cannon's beam: one or the other |
| Flamethrower | tier 2 or 3 | a short cone of fire that sets the crowd burning | tier 2's Legendary until 2026-12-03 (the Boombox's now); its burning is close to the Poison Flask's puddles, and its cone to the Electric Guitar's |
| Bowling Ball | tier 1 or 2 | rolled along the floor, it bowls through every body on its path (they tumble aside) and rolls on to a wall, up stairs and off ledges | the only shot that keeps to the ground; its roll is the Dice Cup's |
| Star | tier 1 | a glowing star in the hand, flicked overhand: it curves onto the nearest bodies, and a new one appears in the hand | the tier 1 Legendary until 2026-12-03 (the Hand Crossbow's now); homing and a throwing hold. It was the Star Book (`magicbook4`) |
| Prism Gun | tier 3 | a beam of light that splits into a rainbow fan at the first body it hits | a split where it hits, apart from the Multi Pistol's fan (at the muzzle) and the Lightning Staff's chain |
| Spear Gun | tier 2 or 3 | the spear skewers everything on its line and carries the pile with it, dropping it at the first wall | **taken as tier 4's Harpoon Gun** (2026-12-05) |
| Bubble Blower | tier 1, 2 or 3 | slow bubbles that hang in the air where they stop; a body walking into one pops it | a field laid ahead of the crowd; a bubble pops once, where the Poison Flask's puddle ticks. A plain pick for a free twin (2026-12-06, the user kept it beside the Flare Gun): the flask's job done weaker, a small piece on its zone code that pops once instead of ticking. Offered for the Mandrake as Bog Bubbles, bubbles of green swamp gas (2026-12-08; the frog was picked) |
| Sap Gun | tier 2 or 3 Legendary | a glob of glowing gold sap splats on a body and the bodies pressed against it, gluing them into a clump with strings of sap between them and slowing them a little; for a few seconds a blow on any body of the clump hurts all of it, the team's shots too ("hit one, hurt them all"); every 6th shot a sap bomb gluing a wide clump | offered for the Mandrake (2026-12-08; the frog was picked). The only weapon that shares damage; part of its worth is the team's, which the balance tool does not count |
| Leaf Blower | tier 2 | a cone of wind that shoves the crowd back; bodies slammed into walls or into each other take the damage | collisions as the damage; its cone and shove are close to the Electric Guitar's: one or the other |
| Shrink Ray | tier 3 or 4 | each hit shrinks the body a step, and at the smallest it pops | a size for each body on the client. Offered as the Poison Flask's free twin and turned down as too strong for one (2026-12-06) |
| Paintball Gun | tier 2 or 3 | painted bodies take more damage from everyone for a few seconds | team support; the balance tool would have to count the others' damage |
| Water Gun | tier 2 or 3 | soaked bodies slow a little and conduct: the Lightning Staff jumps further through them, the Ice Hammer freezes them longer | combos with the others' weapons: a soaked state they read. **Its plain take** is a pick for a free twin (2026-12-06, the user kept it beside the Flare Gun): a stream that soaks and slows a little (`EnemyMovementService.Slow`, the Boombox's), no combos |
| Pirate Cannon | tier 3 | a cannonball that skips across the floor, a blast at each skip | close to the Grenade Launcher's bounce |
| Spike Ball | tier 2 | a ball on a chain swung round you, hitting whatever it passes | around you, as the Boombox is: one or the other |
| Bee Gun | tier 2 or 3 | bees that chase a body and sting it | the Star's homing and the class's summons |
| Chicken Wand | a Mythic's big move | turns a body into a chicken that cannot attack for a few seconds | a hold by section 2's measure: only as a rare move on a cooldown |
| Shark Launcher | **tier 4 Mythic, the store's exclusive in the Tornado Fist's place (the user, 2026-12-07)** | a shark swims under the floor toward the aim, only its fin cutting the ground, then leaps up and bites, throwing what it hits into the air (the first idea; built flying onto the aim instead, 2026-12-07: section 3) | offered beside the Tornado Fist and kept (the user, 2026-12-05: "I like the shark launcher too"). The only shot that comes up from below; its run along the floor is close to the Dice Cup's roll. Offered as the Poison Flask's free twin and turned down as too strong for one (2026-12-06): it stays a Mythic idea. **The look (the user, 2026-12-07)**: a whole shark launched, never a shark head on a tube, massive on the shoulder, its jaws the muzzle and its tail behind the head where the owner's camera sees it. Concept prompts in `Assets/models/GunSources/SharkLauncher/concepts/CONCEPTS.md` (a cradle with a tank of sharks on the back, a glass tank, an armoured war shark, and the cradle on the shoulder from the camera). **Modelled 2026-12-07** to the concept the user pointed at, `water_trough/raw_2` (a brass ramp, a channel of water, the war shark lying in it, a ram on a piston behind its tail): `Assets/models/GunSources/SharkLauncher/make_sharklauncher.py`, Models.md section 66; in Blockbench, not uploaded. **Into the game 2026-12-07** (the user: "the most satisfying and juicier it can be ... a big bundle for it"): its row in section 3's tier 4 table. Its score is the top of tier 4 (Balance.md section 3: 7.21, 615 a second into a boss) |
| Mine Launcher | tier 4 Epic | sticky mines shot onto the floor, up to 6 out, each blowing when bodies walk over it | offered for the Arsenal's Epic (2026-12-05): the only trap, but shot into a crowd it blows at once, the Rocket Launcher with a delay |
| Firework Launcher | | a rocket that bursts into coloured sparks over the aim | **dropped** (the user, 2026-12-03): the Rocket Launcher in other colours |

**The tier 3 Epic for free players** (2026-12-06: the Poison Flask goes to the Witch, and the Flare Gun went to
tier 1). **The user picked the Freeze Ray** (section 3); the others stay here as ideas, for a twin or a slot later. What it had to be: a rifle tier gun, a clear step up from the Grenade Launcher when a player looks at the two
side by side; a trick plainer than the flask's puddle (it is the twin, never the better buy); on pieces already built;
scored in the flask's band (4.60), never under it. Not the tier's lob and blast (the Grenade Launcher), chain (the
Lightning Staff), cone and shove (the Electric Guitar) or the Prism Gun's split (the Mythic's planned twin).

| Name | What it does | Built on | Note |
| --- | --- | --- | --- |
| **Freeze Ray** (picked, section 3) | a chunky ray rifle: each shot is a bolt of frost that chills what it hits; a body slows as the chill builds, chilled through takes more from every blow, and one killed then shatters into ice that hits the bodies round it | the debuffs' Chill (`DebuffsService`: the slow to half, the brittle, the shatter onto the 6 nearest), a weapon's own `TGun.Marks`, as the Flare Gun's Burn is | data, a model and effects. The Ice Hammer (tier 4's open Epic) freezes and shatters too: it goes back to the ideas, or takes another trick |
| **Plasma Gun** | a slow glowing ball you watch fly down the aim, burning through every body on its line until it hits a wall or its reach ends | a shot that flies (`ProjectileSpeed`) with `Pierce` (check that a flying shot pierces today) and `PierceKeep` | the Laser Cannon's line made slow and seen: one ball a shot, not a beam swept, so the two read apart; the Harpoon Gun carries what it goes through, this goes on |
| **Nail Gun** | a heavy nailer firing fast: each nail goes through two bodies, and what it kills is nailed to the wall behind, the body flying back onto it and hanging there a moment | `Pierce`, `Knockback`, the kill's flight through `launches` (the Spatula's), ended on the wall | the plainest: a fast rifle whose kills show it, every time |
| **Glue Gun** | blobs of glue that splat on the body hit and the bodies pressed against it, slowing them as it sets (a slow, never a hold: section 2) | `SplashRadius` and `EnemyMovementService.Slow` (the Boombox's) | the Boombox slows too, round you in tier 2: this one is aimed |
| **Mine Launcher** | sticky mines shot onto the floor ahead, up to 6 out, each blowing when bodies walk over it | a new trap (a mine waits on the floor for a body) | a launcher reads as an upgrade, but it is the second explosive launcher in the tier beside the Grenade Launcher, and new work |

Ruled out: an acid or poison rifle (the flask's poison, still in the game), a shock rifle (the debuffs' Shock strikes
the nearest bodies: the Lightning Staff's chain in the same tier), a snowball gun (Survive a Million Monkeys' Snowmaker).

**The Gold Guns pack is better as skins** (`TGun.Skins`): a Gold AK-47 or a Gold Sniper on the guns already in, so no
two weapons kill the same way. Its M79, RPG-7 and Vepr-12 are used above as models only.

## 6. The models

- **Formats.** The Tugkandeman weapons and the Gold Guns are Blockbench files (`.bbmodel`), as the BlockyGunz pack
  was (Models.md section 20 is the way in). The grimoires (the Eye Book's), the flintlocks and the Lightning Staff are
  Minecraft item models (`.json` plus their PNGs): open each in Blockbench and save it as a `.bbmodel` first.
- **Glow.** These packs keep what glows in a separate `<texture>_e.png` that a shader lays over the base in Minecraft.
  In game it is the emissive mask (every gun has one: `gunSpin`'s heat). The renders merge it in.
- **The Ghost Katana's UVs** are written for the model's 32 while its texture says 64: read at 64 its blade does not
  show. Its in-game JSON draws it at 32.
- **Animated textures** (the Magnet Hammer's sparks, the Ghost Katana's petals, the Poison Rifle's flask, the
  Spatula's sparks) are strips of frames; the renders show the first.
- **Licences.** The SamusDev pack (Lightning Staff) allows editing for "your servers or contents" and
  forbids reselling the models; written for Minecraft, so confirm a Roblox game is covered. The Tugkandeman,
  grimoire, voxelspawns and Gold Guns folders hold no licence file: confirm each before upload.
- **Renders.** `candidates/render.py` draws them offline through `bbrender.py`
  (`Assets/models/GunSources/StarterMinigun/`), glow and the Ghost Katana's UVs included. Each card is sized to its
  own model, so sizes do not compare across cards.

## 7. Order of work

1. The user's call on section 2's open question (the rarity by tier is done).
2. The throwing hold, then the Fireball, on splash that fits today; the Star and the Poison Flask follow on it with
   homing and ground zones.
3. The Multi Pistol and the Rocket Launcher, which fit today: the specials' price bands and the weapons screen's
   look for Rare to Mythic, on guns that need no new piece.
4. One piece at a time from section 4, each with the weapons it opens: the melee swing (built with the Spatula,
   2026-12-02: the Ice Hammer and the Whip next on it), then
   the slam ring (the Ice Hammer and the Boombox), the cone and floor jets (the Electric Guitar), the dice's roll (the
   Dice Cup), homing (the Skull Staff). Chain hits, ground zones and the beam are built.
   Tier 4's three of 2026-12-05: the Harpoon Gun on Bull Rush's carry, the Skull Staff on homing, the Tornado Fist
   on the Eye Book's pull and `launches`.
5. For each weapon: its numbers with an overrides file in `tools/lune/guns.luau` (Balance.md section 5), its model
   (section 6), its effects and its sound round. A weapon stays silent until its sound round.
