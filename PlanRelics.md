# Relics

**Renamed 2026-12-22 to plain words** (the user: "something easier, just like the potions"): 27 of the 33. The ids, data files, kinds and models
keep the first names (Troll Tooth's file is `TrollTooth.luau`, its `ModelName` `TrollTooth`), so Models.md says those; players see the
new ones. Saves are carried over by DatabaseService's migration 3 -> 4.

Planned 2026-12-11 from the user's ask: the run's items, as Survive a Million Monkeys' contraband and Megabonk's items
are, some a plain stat and some doing something of their own, and called something with more flavour than "items"
(as quests became MISSIONS). Studied first: Ballarc's items (stat bundles, one entity a copy) and augments (behaviour
modules, mostly written into the services by hand), Megabonk's items (one object a held item with its copies, hooks
for a hit, a kill, a tick and a change of copies; item damage never sets items off again; procs capped a tick), and
35 of SAMM's 50 contraband (`samm/contraband/`: 13 stats, 22 behaviours, three rarities, an Ammo slot held one at a
time, shown in the Index with how many were picked up).

## 1. The decisions

- **The name is RELICS** (the user's pick). The code says Relics too (`RelicsService`, `DataCore.Relics`): never
  "Items", which the HUD already uses for the HEAL ALL / NUKE ALL strip (`HudController/Items`).
- **Any stat may be a relic** (the user: a player wants damage from a relic too, never "bad, I already have damage
  from the cards"). A stat relic adds into the one passive sum (`passives.Get`), so it stacks with the cards, the
  potions and the equipment and reaches every reader they reach. This replaces PlanEvents.md section 12's "the items
  are effects, never a stat".
- **DEFENSES** is the one word for statues, pods and every future thing a class puts down that monsters bite
  (Stone Ward is an ability, and Bone Shield, a potion, was once Bone Ward, so not "wards"). Ability text that means all of them says
  defenses.
- **Copies stack**, each copy after the first adding its relic's `PerCopy` (linear, with an explicit cap where one
  is needed). A chance past 100% is a sure proc.
- **The Ammo slot** holds one Ammo relic: a new one of another kind takes its place (the old one is lost), a copy of
  the one held stacks.
- **Rarities**: Common, Rare, Epic, Legendary (`ERarities` 1, 3, 4, 5), one a chest (PlanEvents.md section 12).
- **Where they come from, for now**: the treasure hunt's Wooden Chest (section 5). The Gold-bought chest, the other
  chests and the event prizes come later.
- **The models** were to be the user's (section 7 has each one's brief); on the user's ask they were generated in
  bulk from one kit (2026-12-11: `Assets/models/Relics`, Models.md section 85), then uploaded into the Game place
  (`ReplicatedStorage.Models.Relics`, in all three places). **A relic's picture is that model rendered** (`TRelic.Icon`,
  `Assets/models/Relics/icons.py`), in the match and the Index (the user, 2026-12-12: first "add them as models in
  viewportframes", then the same day pictures everywhere, as the bosses' and events', for the phone's cost).
- **Nothing is saved but discovery** (the Index's RELICS tab, section 6): a relic lasts the run.

## 2. The list

Numbers measured on 2026-12-16 (`tools/lune/relics.luau`, Balance.md section 19). "Per copy" is what each copy after
the first adds.

| # | Rarity | Relic | What it does | Per copy | Kind |
| --- | --- | --- | --- | --- | --- |
| 1 | Common | Big Tooth | +8% damage | +8% | stat Damage |
| 2 | Common | Bat Wing | +8% fire rate | +6% | stat FireRate |
| 3 | Common | Monster Eye | +8% crit chance | +6% | stat CritChance |
| 4 | Common | Spiked Fist | +15% damage to bosses | +10% | stat BossDamage |
| 5 | Common | Croc Skin | 8% less damage taken | +6% | stat Armor (the cards' cap, 60%) |
| 6 | Common | Frog Heart | +20 max health | +20 | stat MaxHealth |
| 7 | Common | Goblin Boot | +6% walk speed | +4% | stat WalkSpeed (the cards' cap) |
| 8 | Common | Bitten Coin | Gold jackpots on kills 50% more often | +25% | stat JackpotChance |
| 9 | Common | Rock Head | +15 max health, and your defenses get +15% health | +15 of each | stats MaxHealth, DefenseHealth |
| 10 | Common | Fire Bug | 8% of hits set monsters on fire | +4% | Proc Burn |
| 11 | Common | Toad Poison | 8% of hits poison monsters | +4% | Proc Poison |
| 12 | Common | Ice Feather | 5% of hits chill monsters | +3% | Proc Chill |
| 13 | Common | Turtle Shell | Blocks one blow every 20 seconds | 2 s sooner, 8 s at least | Shell |
| 14 | Rare | Zap Bones | Your hits arc lightning to 2 nearby monsters for 30% of the hit | +1 monster | Arc |
| 15 | Rare | Evil Bomb | Kills have a 10% chance to explode for half the monster's health | +5%, 70% at most | Bomb |
| 16 | Rare | Bug Jar | A burning or poisoned monster that dies passes it to 1 nearby monster | +1 monster | Fleas |
| 17 | Rare | Spiky Collar | When you're hurt, monsters around you lose 15% of their health | +10%, 60% at most | Thorns |
| 18 | Rare | Coin Bag | Each cleared wave, the Gold you hold earns 3% interest, up to 300 | +2%, +200 | Purse |
| 19 | Rare | Ghost Lamp | Using an ability sets off a burst taking 15% of the health of monsters around you | +10% | Lantern |
| 20 | Rare | Hungry Worm | Heal 1 health a kill | +1 | stat Lifesteal |
| 21 | Rare | Bone Timer | Abilities recharge 8% faster | +6% | stat Haste |
| 22 | Rare | Thunder Horn | Your Ultimate fills 10% faster | +8% | stat UltimateCharge |
| 23 | Rare, Ammo | Boom Bullets | Your hits burst for 25% of the hit around where they land | +15% | BlastRounds |
| 24 | Rare, Ammo | Silver Bullets | +60% damage to monsters at full health | +30% | stat FreshDamage (new) |
| 25 | Epic | Kill Counter | +4% damage for every 500 kills this run | +2.5% | Tally |
| 26 | Epic | Dragon Gold | +2% damage for every 1,000 Gold you hold, up to 60% | +1% | Hoard |
| 27 | Epic | Toxic Crystal | Monsters you set on fire are poisoned too; with 2, monsters you poison catch fire too | unlocks at 2 | Toxic Crystal |
| 28 | Epic | Angry Tusk | Up to +50% damage as your health falls | +25% | Tusk |
| 29 | Epic | Giant's Club | 3% of hits deal 10x damage | +1.5% | Club |
| 30 | Legendary | Ghost Candle | A blow that would down you leaves you at half health instead (once a run) | once more | Candle |
| 31 | Legendary | Boom Barrel | Every 10th kill explodes. Every 10th explosion you cause is bigger and deals 5x damage | 2 sooner, every 4th at most | Keg |
| 32 | Legendary | Red Moon (Blood Moon until 2026-12-27; its ids keep it) | After your Ultimate, every other relic counts one more copy for 20 seconds | +10 s | Idol |
| 33 | Legendary | Poison Flower | 15% of hits poison monsters, and your poison grows up to 150% stronger after 6 seconds | +50% | Proc, stat PoisonRamp |

- **"Your hits"** are what a weapon or an ability deals (`WeaponService/Hit`, the abilities' field): never a burn's
  or a poison's tick, a debuff's burst, an equipment trick or a relic's own blow, so no relic sets another off (Eel
  Spine never arcs off a Boom Bullets burst). A kill by a relic's blow still counts as a kill (Evil Bomb off an arc).
- **"An explosion you cause"** (Boom Barrel): a hit by a weapon of the Blast kind, and a relic's own burst (Evil Bomb,
  Boom Bullets, Ghost Lamp).
- **Each proc is capped** per player and relic, so a minigun and a crowd of 200 cost what a pistol does: an arc or a
  burst a 0.2 s, a chance rolled for each body of a volley up to 6 bodies.
- **Bosses**: the health-share blows (Evil Bomb, Ghost Lamp, Spiky Collar) take a small part of their share from a boss, as a
  poison does (DebuffsCore's `POISON_BOSS_SHARE`); a chill never reaches one (DebuffsService's rule).

## 3. How it is built

- **Data**: `src/Global/Data/Relics/*.luau`, `TData.TRelic`, ids in `ERelicsIds` (never reused), registered as
  `DataCore.Relics`. A record has its rarity, its words (`Description` with `%d` for the number its copies make),
  optional `Stats` (passive, `Value`, `PerCopy`), optional `Kind` (the module that runs it, with its own numbers in
  `Numbers`), optional `Slot = "Ammo"`, `PictureView` (the angle its model is drawn from) and `Enabled`.
- **`RelicsCore`** (shared): a relic's amount at a number of copies, the stat sum of a holding, the roll by rarity
  weights, a description's text.
- **`Game/Server/Utils/relicsHeld`**: the leaf holding each player's copies and their stat sum (the cards'
  `upgradeStats` twin): `passives.Get` and `passives.Shape` add it, `CharacterService`'s armour reads it.
- **`RelicsService`** (Game server): grants (`Grant`, `GrantRolled`), the Ammo slot, the run's reset, Red Moon's
  extra copy, the stat sum written into `relicsHeld`, max health raised as a Frog Heart comes, and the hooks handed to
  the kinds. **`RelicsService/Kinds/*`**: one module a `Kind`, answering `Types.luau`'s contract: `Hit`, `Killed`,
  `Guard`, `Hurt`, `Cast`, `Ultimate`, `WaveCleared`, `Step`, `Changed`, `Clear`. The service keeps a list of holders
  a hook, so a hook nobody holds costs nothing. **`Kinds/Shared.luau`**: what the kinds deal with (a burst, an arc, a
  debuff laid, the nearest bodies), always marked as a relic's own blow.
- **The hooks** (the new ones in bold): `WeaponService/Hit`, Smack's and Dice's blows and the abilities' field call
  **`RelicsService.Hit`**; `EnemiesService.OnEnemyDied` and `OnEnemyKilled`; `CharacterService.AddGuard` and
  `OnHurt`; `RoundService.OnRoundCleared`; **`AbilityService.OnCast`** (a signal: AbilityService is global);
  **`DebuffsService.OnLaid`** (Toxic Crystal) and **`OnAfflictedDied`** (Bug Jar).
- **New passives**: `DefenseHealth` (the statues' and pods' health, read where each is put down), `FreshDamage`
  (EnemiesService's `scaleOf`, a body still at full health), `PoisonRamp` (DebuffsService's poison tick, by how long
  it has stood). A relic's stat that shapes a weapon (CritChance) shapes it on both sides: every client knows
  everyone's relics.
- **The client**: `RelicsController` (Game client) keeps everyone's copies, hands each player's stat sum to
  `wornEquipment.SetRelics` (so walk speed, fire rate, crits, haste and the rest are worked out as the server does),
  and draws the squad screen's cards, the toasts and each proc's tell.
- **Network** (`blink/Server/Relics.blink`, hot network): `Held` (who, which, copies, how it came: a sync is silent,
  nothing sounds on load), `Lost` (Ammo replaced), `Reset`, `Boost` (Red Moon's time), `Proc` (a relic's tell
  where the client cannot work it out, throttled). Nothing from the client: nobody asks for a relic.

## 4. Juice (the user: "the most satisfying and juicier it can be")

- **Found** (2026-12-12, the user: "it should be an actual object in the 3d space without viewportframe"): the chest's
  lid flies and the relic's own model is thrown up out of it, hangs turning in a shaft of light in its rarity's colour
  (streams of light climbing it, a fan of rays behind it, pixels orbiting it), then is pulled into its taker
  (`Client/Utils/relicShow`, VFX.md 95); only as it lands does the HUD show it: the slot opens (the row slides to
  make room), punches, its count ticks up with a pop. A toast slides in with the rarity tag, the name, NEW or x2, and
  the line of what it does. Its rarity's reward sounds (`uiSounds.Reward`), a Rare one with a bigger burst and a
  shake. A teammate's find is a small line on their toast.
- **Working**: **a slot flashes and bumps each time its relic does something**, so a player sees which relic is
  carrying them (Megabonk's lesson). Timed ones (Turtle Shell, Ghost Candle spent, Red Moon) sweep their recharge
  over the slot; growing ones (Kill Counter, Dragon Gold, Angry Tusk) show their bonus now (+7%).
- **In the world**, each in the house look (glowing pixels, the shared glow layers, VFX.md):
  - Fire Bug, Toad Poison, Ice Feather, Toxic Crystal, Bug Jar: the debuffs' own tints and leaps (laid through
    DebuffsService, so drawn as a weapon's are).
  - Zap Bones: the shock's own leap from the struck body to each target (`Enemies.DebuffBurst`).
  - Evil Bomb, Boom Bullets, Boom Barrel, Ghost Lamp: a burst sized to its reach; the Keg's bigger, with a shake
    for its owner.
  - Giant's Club: a heavy thump, the number drawn big, a short shake for its owner.
  - Turtle Shell: a shell of light pops round the body as it eats the blow.
  - Spiky Collar: a ring of spikes bursts out of the body.
  - Ghost Candle: a blue flash, ghost fire rising, the monsters round thrown back, the screen's colour drained a beat.
  - Coin Bag: coins burst out over the player at the wave's clear, "+N INTEREST".
  - Red Moon: every one of the holder's cards on the squad screen glows red, its count showing its extra copy in red until it ends.

## 5. The treasure hunt's chest

Each Wooden Chest gives one relic as it opens: **90% Common, 10% Rare** (the worst chest, the free one). It goes to
the player who dealt the most to its mound among those who have had none from this hunt yet, else to its top
digger: about one relic a player a hunt, and a strong player cannot take them all. The relic flies out of the chest
(section 4).

## 6. The UI

- **No HUD row** (2026-12-12, the user: "the player relics should not appear in the screen, only on the squad UI, just
  like in SAMM"): every player's relics are cards on their squad row, a hover (a tap on a phone) shows what one does,
  and one's own has DROP; a dropped relic lies on the floor for anyone to GRAB (Architecture.md, RelicsService).
- **Toasts** for a find and a drop (section 4).
- **The Index**: a RELICS page after POTIONS: discovered count, every relic's card (its model, dark under the padlock
  until found), the stage (the model floating, turned by a drag), RELIC and its rarity (and AMMO) as tags, its line at
  one copy, FOUND and RARITY (a four-cell bar). Each copy a run gives counts once (`RelicsService.OnFound`, the Game
  place's `IndexService`, saved as `TProfile.Relics` by name, `Index.RelicsSync` / `RelicsSeen`), revealed as an
  enemy is. `index discover|forget relics|<relic>` tests it.

## 7. The models (made in bulk, round 3, uploaded, their icons rendered from them: Models.md section 85)

**All 33 remade and in the game (2026-12-22, round 5): Models.md 131, `Assets/models/Relics/round5/`. Everything below in this section is the OLD plain models'** (8 pixels a
stud, 60 to 200 triangles, one shape and one tell): say what each relic IS from it, never how a new one looks or how much it has.

**Made 2026-12-11** (the user's "make the relics models in bulk in our style"): `Assets/models/Relics/relics.py`
writes all 33 (`<Name>.bbmodel`, and `Relics.bbmodel` with every one on a shelf), each on its own map with its glow
twin; `preview/sheet.png` is every one as its picture will show it. **Round 2 the same day** (the user's quality
pass, with concepts for the boot, the feather and the flower, and "you can increase the poly count of each one for
more detail"): 24 to 328 triangles each; round 1 is kept in `versions/round1/`. **Round 3** (the collar "a belt
instead of a collar", the boot's strap and foot, the feather's two sides, then a pass on faces only a strip of which
showed): 5,510 triangles in all; round 2 is kept in
`versions/round2/`. Where a model left its brief below, and why:

- **2 Bat Wing**: an arm from a shoulder up to the wrist, three fingers fanned from the wrist, a thumb claw on it.
- **7 Goblin Boot**: green leather on a wooden sole and heel, the toe curled right over, a tan cuff, a dark strap
  with a gold buckle, laces (the user's concepts); the patch is on the foot's side.
- **12 Ice Feather**: a pale quill from a cut nib to the tip, five barbs a side with a notch between each two,
  down at its foot, four frost crystals, its two sides nearly as wide as each other (the user's concepts and word).
- **17 Spiky Collar**: as it is worn, not lying flat: a strap stood in a ring, a loop at its throat holding a ring
  with a name tag, the buckle small at its nape with the strap's end through it, six thorns bent up. Round 2's thick
  ring with a big buckle in front was "a belt instead of a collar".
- **18 Coin Bag**: the pouch is one piece through the cord; the cord is knotted in front, its two ends hang with
  a gold bead each.
- **33 Poison Flower**: a lily: six long petals arched out of a calyx, the lower ones hanging, three stamens, two
  leaves, a bent stem (the user's concepts).
- **11 Toad Poison, 25 Kill Counter, 19 Ghost Lamp, 22 Thunder Horn**: a tag on a string round the vial's neck, a
  tooth hung on the tally's cord, four feet under the lantern, a gold mouthpiece on the horn's point.

- **3 Monster Eye**: the eye sits in the jar's mouth, half out of the brine, its iris to the front. Glass here is
  painted and cannot be seen through, so an eye inside the jar would not be there.
- **5 Croc Skin**: square at its foot and round at its top, a keel of knobs down two flats, a dark rim. The long
  bevelled hexagon read as a cut emerald.
- **10 Fire Bug**: its belly is wider than its shell all round, so the fire is its outline as well as the split.
- **12 Ice Feather, 28 Angry Tusk**: 23 and 21 pixels tall (a long thin thing reads smaller than its length).
- **21 Bone Timer**: four turned posts, one standing cornerwise on each cut corner of its plates (three stood
  off-centre on eight sides): 328 triangles, the fullest relic.
- **22 Thunder Horn**: the lightning is alight in the dark of its mouth (a bolt on a gold rim), and a second gold band
  sits up the horn; a zigzag painted down a horn eight pixels thick was mould.
- **24 Silver Bullets**: the cross has a long foot (3 x 5), never a plus sign (a health pickup: Textures.md 4).
- **26 Dragon Gold**: three coins lying, one leant on them, the Gem, the scale: 234 triangles (a coin is 44).
- **29 Giant's Club**: four studs, one a side, so it reads from behind too.
- **32 Red Moon**: its eyes are alight (red, two pixels square) under a brow, and it has teeth.

**One kit, made in bulk.** Every relic is a small prop in the house style: pixel-painted (sharp pixels, sampled
`Pixelated`), chunky, every part joined to the next (never held off on a bracket), no part through another, no bare
box where a fitting is meant, every face open to the air kept (Models.md sections 72 and 77). They are icons first:
**each must read as its silhouette at 64 px**, so one big shape a relic, a second for its tell, a glow only where
said.

- **Scale**: 0.125 studs a pixel (the equipment's), each relic about **14 to 20 px** on its longest side, so they sit
  together in a row at one size.
- **Budget**: **60 to 200 triangles** each at first; round 2 goes to 328 on the user's word ("you can increase the
  poly count of each one for more detail") (an icon, and maybe a drop in the world later: section 58's thing that
  flies in numbers). A taper is one mesh, never steps of boxes.
- **The parts to reuse** (made once, painted and sized per relic): a **tooth** (a four-sided prism tapering to a
  point, one bend), a **jar** (an eight-sided prism with a lid band and a cork or cloth top), a **vial** (a thin
  eight-sided prism, a neck, a cork), a **coin** (the chest's own `WoodenChest/Coin.bbmodel`, 44 tris), the **Gem**
  (`Gem.bbmodel`, 30 tris), a **bullet** (an eight-sided case, a tapered nose), a **feather** (one flat tapered
  blade, a quill), a **dome** (a low eight-sided dome), a **crystal** (the meteor crystal's prism), a **bone** (a
  shaft between two knobs), a **pouch** (a tapered box drawn in at the neck), a **barrel** (an eight-sided prism
  with two bands), a **heart** (two lobes and a point, one mesh).
- **Glow**: only the part named, `EMISSIVE` as the chest's (Models.md 77), so a relic's tell is lit and the rest is
  not. Legendary ones always have one.
- **Colours**: each relic's own; never the rarity's (the slot's edge carries rarity). Hex values below are a start.
- **The picture**: rendered the same way for all (one camera: three quarters from the front right, 25 degrees down,
  the relic filling 80% of a square, no floor, transparent), into `Assets/ui/rendered/` and `EIcons` as `Relic<Name>`
  (UI.md, "Icons"), then named in its data's `Icon`. The file is `Assets/models/Relics/<Name>.bbmodel`.

Each relic (silhouette, parts, colours, glow, pose):

1. **Big Tooth**: one big molar-fang, tapered and slightly curved back, a root of two short prongs at its base.
   Parts: tooth (1). Cream `#E8DCC0` with a brown root `#6B4A2E`, a dark crack up one side `#9C8A6A`. No glow. Stood
   upright, the curve toward the camera's left.
2. **Bat Wing**: a folded bat wing as a fan: three finger bones (thin tapered prisms) out of one knuckle block, a
   flat membrane mesh between them with a scalloped bottom edge. Parts: 3 bones, 1 knuckle, 1 membrane. Bones
   `#3A2A3E`, membrane `#5E3A5A` with darker veins. No glow. Held open, the knuckle low.
3. **Monster Eye**: an eyeball (an eight-sided ball, cut corners) in a small jar of green liquid. Parts: ball, jar.
   Eye white `#F0EEE0`, iris yellow `#E8C030`, slit pupil black; jar glass pale `#B8E0C8` with the liquid
   `#5ACB6A` painted to two thirds. Glow: the iris only. Iris toward the camera.
4. **Spiked Fist**: one fat knuckle bone, two lumpy knobs on a short shaft, a nick out of one knob. Parts: bone (1).
   Bone `#D8CBA8`, shadow `#A89870`, a green stain `#7A8A3A`. No glow. Lying slightly tilted.
5. **Croc Skin**: one thick plate, a long hexagon with a ridge down its middle (a keel), bevelled edge. Parts: plate
   (1 mesh). Green `#4E7A3A`, ridge lighter `#7FAE52`, edges dark `#2E4A24`. No glow. Stood up like a shield.
6. **Frog Heart**: a chunky heart, two lobes and a point, one stub of a vessel on top. Parts: heart (1), vessel (1).
   Red `#C8303A` with green patches `#6AA040` like a frog's skin. Glow: a soft pulse spot in the middle (the heal
   tell). Point down.
7. **Goblin Boot**: one small boot, L-shaped, the toe long and curled up, a cuff at the top. Parts: boot (1 bent
   mesh), cuff (1). Leather `#7A4E2A`, cuff `#5A3A1E`, a patch `#A0703A` stitched on. No glow. Side on, toe right.
8. **Bitten Coin**: the game's coin with a bite taken out of one edge (teeth marks). Parts: coin (1, the chest's
   with a notch cut). Gold `#F2C040`, the bite's edge darker `#B88A20`. Glow: the coin's own (0.6, as the pickups).
   Turned 30 degrees off the camera so the bite shows.
9. **Rock Head**: one faceted rock (8 to 10 faces), a rune cut into its front face. Parts: rock (1). Stone
   `#8A8A92`, shade `#5E5E68`; rune `#5AC8FF`. Glow: the rune. Sat flat.
10. **Fire Bug**: an oval beetle: a shell in two halves (wing cases) split down the middle, a head, six short legs
    as stubs. Parts: 2 shell halves, head, 6 legs. Shell black-red `#3A1A18` with an orange split line, belly
    `#FF8A2A`. Glow: the belly and the split. Three quarters from above.
11. **Toad Poison**: a small vial with a cork, a drop of green running down its side. Parts: vial, cork, drop. Glass
    `#C8E8D0` mostly see-through-looking, venom `#6AE04A`, cork `#9A6A3A`. Glow: the venom. Upright, slight tilt.
12. **Ice Feather**: one long feather, flat, its tip curling, frost crystals along its edge. Parts: feather blade,
    quill. Pale blue `#BFE6FF`, white edge `#FFFFFF`, quill `#7AA8C8`. Glow: the edge's crystals, faint. Diagonal.
13. **Turtle Shell**: a low dome of hex plates on a flat rim, seen from above-front. Parts: dome, rim. Plates
    `#6A8A3A` with dark seams `#3A4A20`, rim `#A89060`. No glow. Tilted toward the camera.
14. **Zap Bones**: four vertebrae (rounded blocks with a fin each) on a gentle S curve, joined end to end, the gaps
    lit. Parts: 4 vertebrae, (joins are the blocks touching). Bone `#D0D8E0`, fins blue-grey `#7A90A8`; the joins
    `#FFE85A`. Glow: the joins (lightning between bones). Lying along the S.
15. **Evil Bomb**: a round bomb (an eight-sided ball) with an imp's face carved in it (two slanted eyes, a toothy grin)
    and two short horns, a fuse out of the top with a spark. Parts: ball, 2 horns, fuse, spark. Iron `#3A3A44`, face
    cut `#FF6A20`, horns `#8A2A2A`, spark `#FFD040`. Glow: the face and the spark. Face to the camera.
16. **Bug Jar**: a squat jar, cloth over its mouth tied with string, three fat fleas on its outside. Parts: jar,
    cloth, string band, 3 fleas (tiny blocks with legs painted). Glass `#C8D8C0`, cloth `#C8A870`, fleas `#3A2A1A`.
    No glow. Upright.
17. **Spiky Collar**: a thick ring (eight sides) with six thorn spikes out of it, a buckle on one side. Parts: ring,
    6 spikes, buckle. Leather `#5A3A2A`, thorns `#7A9A3A` darkening to the tip `#3A4A1A`, buckle `#B0A070`. No glow.
    Lying flat, tilted up toward the camera.
18. **Coin Bag**: a pouch drawn in at the neck by a cord, a coin peeking out of the mouth, a patch on its belly.
    Parts: pouch, cord, coin (the kit's). Cloth `#8A5A3A`, cord `#C8A060`, coin gold. Glow: the coin. Upright,
    slumped a little.
19. **Ghost Lamp**: a small square lantern, four corner posts and a top and base, a ring handle grown out of the
    top, a wisp of blue fire inside. Parts: frame (base, top, 4 posts), handle, flame. Iron `#4A4A52`, flame
    `#6AD0FF` with a white core. Glow: the flame. Upright.
20. **Hungry Worm**: a fat leech, a tapered segmented body (one mesh, 5 segments as bands), a round sucker at the front.
    Parts: body (1). Dark red `#5A1A2A`, belly `#8A3A4A`, bands `#3A0E1A`. Glow: none (or a faint red sucker). Curled
    in a C.
21. **Bone Timer**: two glass cones point to point in a frame of two bone plates and three bone posts, sand in
    the bottom. Parts: 2 cones, 2 plates, 3 posts, sand. Bone `#D8CBA8`, glass `#C8E0E8`, sand `#E0B850`. Glow: the
    sand, faint. Upright.
22. **Thunder Horn**: one curved horn (a tapered prism bent in one arc), a gold band at its mouth, a lightning mark
    painted along it. Parts: horn (1), band (1). Horn `#E0D0B0` to `#6A5A40` at the tip, band `#F0C040`, mark
    `#FFE85A`. Glow: the mark. Mouth toward the camera.
23. **Boom Bullets**: one fat bullet, its case brass, its nose red with a black band and a fuse stub at the tip.
    Parts: case, nose, fuse. Brass `#D0A040`, nose `#D03A2A`, band `#2A2A2A`. Glow: the fuse tip. Standing,
    leaning.
24. **Silver Bullets**: the same bullet, all silver, a cross etched in its case. Parts: case, nose. Silver `#D8E0E8`,
    shade `#9AA4B0`, cross `#FFFFFF`. Glow: the cross, faint. Standing, leaning the other way (the pair reads as a
    pair, never as one model twice: SAMM's two rounds look alike).
25. **Kill Counter**: a long bone with tally marks cut in groups of five along it, a cord wrapped at one end.
    Parts: bone, cord band. Bone `#E0D4B0`, marks `#4A3A2A`, cord `#8A3A2A`. No glow. Diagonal.
26. **Dragon Gold**: four coins and one Gem settled in a little heap (each resting on another, placed by code as
    the chest's heap is), a small dragon scale stuck in it. Parts: 4 coins, Gem, scale. Gold, Gem blue, scale
    `#B83A2A`. Glow: the coins and the Gem (the pickups'). The heap's top toward the camera.
27. **Toxic Crystal**: three yellow crystals of sulphur out of one lump, green smoke-glow at their roots. Parts: lump, 3
    crystals (the kit's). Sulphur `#F0D040`, shade `#B89A20`, lump `#6A5A3A`; root glow `#7AE04A`. Glow: the roots
    and the crystals' tips. Upright.
28. **Angry Tusk**: one broken curved tusk, its break jagged, red cracks running up it. Parts: tusk (1 bent taper).
    Ivory `#E8DCC0`, cracks `#C8303A`, break `#B8A888`. Glow: the cracks. Curving up.
29. **Giant's Club**: a short knobbly club, thick head with three iron studs, a wrap of cloth at the grip. Parts:
    club (1 taper), 3 studs, wrap. Wood `#7A5A3A`, studs `#7A7A84`, wrap `#B0A070`. No glow. Diagonal, head up.
30. **Ghost Candle**: a fat candle on a small dish with a ring handle, wax running down, a blue ghostly flame.
    Parts: dish, handle, candle, 2 drips, flame. Wax `#E8E8F0`, dish `#6A6A72`, flame `#7AC8FF` with a white core.
    Glow: the flame. Upright.
31. **Boom Barrel**: a small barrel, two iron bands, a skull painted on its front, a fuse out of the top. Parts:
    barrel, 2 bands, fuse, spark. Wood `#8A5A30`, bands `#4A4A52`, skull `#F0F0E0`, spark `#FFD040`. Glow: the spark.
    Upright, skull to the camera.
32. **Red Moon**: a little block idol (a block head with two dark sockets, a body, stubby arms) holding up a
    red moon disc over its head. Parts: head, body, 2 arms, disc. Stone `#5A4A5A`, sockets `#1A1018`, moon `#E03A3A`.
    Glow: the moon and the sockets (red). Upright, facing the camera.
33. **Poison Flower**: a wilted flower, a bent stem, four drooping petals, a glowing green centre, a leaf. Parts:
    stem (1 bent), 4 petals, centre, leaf. Petals `#7A4A8A`, stem `#4A6A2A`, centre `#8AF04A`. Glow: the centre.
    Drooping toward the camera.

## 8. Order of work and status

1. ~~This plan.~~ (2026-12-11)
2. ~~The code~~ (2026-12-11): data (33 relics), `RelicsCore`, `relicsHeld`, `RelicsService` and its 17 kinds, the hooks,
   the network (`blink/Server/Relics.blink`), the client's sums (`RelicsController`, `wornEquipment.SetRelics`), the
   console (`relic give|take|clear`). Linted, compiled, the relics' numbers and the hunt's odds checked headless (90.5%
   Common over 10,000 rolls). **Studio playtest, 2026-12-11** (probe scripts in the server): grants, the Ammo slot's
   swap, the stat sums (Damage, Armor, MaxHealth, FreshDamage), the client's row and a run's reset clearing it all
   worked; Zap Bones's arc dealt exactly its figure (10 x 30%, x1.16 damage, x1.25 at full health). **Not yet seen
   working**: the guards (Turtle Shell, Ghost Candle, Spiky Collar), a burn's ticks, the boost, and a played hunt chest
   (the probe's match sat paused on a wipe).
3. ~~The treasure hunt's chest~~ (2026-12-11, `Hunt.luau`'s `relicTaker`). Not yet played.
4. The HUD (2026-12-11): the row, the flight out of the chest, the toast, a deed's bump, the shell's shade and the
   boost's red, rendered in rur at 1920x1080 (`tools/uimatt/Relics.story.luau`, every moment clean in the sweep).
   **Still to do**: measured at the phone's shape (`phone_measure.py`); a burst of pixels on a landing (UI.md's UI
   particles); **the world's tells** for the bursts (Evil Bomb, Boom Bullets, Boom Barrel, Ghost Lamp, Spiky Collar,
   Ghost Candle, Turtle Shell, Giant's Club, Coin Bag's coins), each filmed in ror before and after (VFX.md): today
   they draw only their card's bump (the debuffs, Toxic Crystal, Bug Jar and Zap Bones already draw through the debuffs'
   own tints and leaps).
5. The squad scoreboard's column: ~~done~~ (2026-12-11), ~~then every relic's card on it, the HUD row gone, the tip,
   DROP and GRAB~~ (2026-12-12, rendered in rur, played by network requests in the Game place; a down-arrow icon for
   DROP still to make: the up one turned would be lit from below). The Index's RELICS page: ~~done~~
   (2026-12-11, section 6; rendered in rur for every moment, the page and its sync seen working in a Lobby playtest,
   where this Linux Studio draws no ViewportFrame at all, the zombies' neither).
6. Balance with `run.luau` (Balance.md gets a section), then PlanEvents.md section 12 told what changed.
7. The models: ~~made~~ (2026-12-11, round 3 after the user's two passes, section 7: built, checked and drawn
   offline, loaded in Blockbench as the `Relics` tab beside `Relics round 1`). ~~Uploaded and their icons~~
   (2026-12-11, the user's "add the relic models onto the game and use them as icons": one MeshPart a relic on one
   pixel sheet, `ReplicatedStorage.Models.Relics` in the Game, Lobby and AFK places). ~~Pictures rendered~~
   (2026-12-12: `TRelic.Icon`, `EIcons.Relic<Name>` by `Assets/models/Relics/icons.py` with the heads' drop shadow, on
   the squad screen's cards, a thrown copy, the toast and the Index; a find out of a chest is the model itself in the
   world: VFX.md 95). A changed model or `icon` angle needs `icons.py` and `build.py --upload` again.
   ~~The model in the world~~ (2026-12-12, `relicShow`, VFX.md 95).
