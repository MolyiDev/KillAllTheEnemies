# Console commands

Open the console with the backquote key (`` ` ``). It opens for everybody in Studio, and in a live server by rank in
the group (moderator 100, developer 200, admin 254) or for the user ids in `GlobalCommandsService`'s `ADMIN_USER_IDS`. Every
argument suggests what it takes: Up and Down pick, Tab writes it in. `who` means: a player's name or display name (or its
start, with or without the @), several parted by commas in quotes (`"@A,@B"`), `all`, or you if left out. A start that
fits two players is refused.

**Using a server command takes your run off the leaderboards** (no kills or wave posted, no record, trophy or NEW
BEST, achievement or badge), and silences the analytics: the whole squad's for that run, yours until you leave the server.
The console says so the first time. Commands aimed at other players take their runs off too. `analytics`, `announce`, `ban`,
`banuser`, `imacheater`, `kick`, `nav`, `reboard`, `resetdata`, `savebackup`, `savehealth`, `switch`, `titles`, `unban`, `unboard` and `visits` don't count.
`imacheater` turns all of it back on, whatever you use.

## The admin panel

The same commands to press instead of type, for everybody who gets the console: the badge at the top left, after SQUAD in
a match and alone in the lobby. Pick players on the left, a card in the middle, how much on the right, and press the
button. It says what it will do, and why when it can't; a red one may have to be pressed twice. A moderator sees only what
a moderator may do (BRING, GO TO, KICK).

- **Pick one player and the panel shows what they have**: the PLAYER tab opens on their level, Gems, orders, weapons,
  classes, gear, cosmetics and potions (press one to see the list), and every card says how much of it they have.
- **GIVE and TAKE**, beside the search, turns every card round: TAKE takes Gems, levels, shards, potions, weapons, classes,
  gear, cosmetics, bundles, passes and achievements away, starts orders over and clears passives. It goes back to GIVE
  when the panel shuts.
- **EVERYTHING** (on PLAYER, pressed twice) gives all there is to own at once: every mission open to Hell, every weapon
  and class at the top level, all gear, cosmetics, gold skins, emotes, titles, passes and bundles (their Gems too). Nothing
  is put on them. Not the champions' crowns and auras, which only a board's #1 keeps, nor shards, potions, orders and
  achievements, which have their own cards. There is no one press to take it back.
- **MISSIONS** (on PLAYER) opens a mission, or all of them, UP TO the difficulty picked, with no level to reach and no boss
  to beat: the missions before it are finished for them, its own goal stays to do. The card says the hardest difficulty open.
  TAKE starts it over, and every mission after it.
- **INDEX** (on PLAYER, in the lobby) discovers a page or the whole index, or forgets it, plays the reveals again and puts
  its prizes back.
- **EMOTES and TITLES** (on GEAR; OWNED in a match) give each one whatever earns it, and TAKE takes back what was given: one
  they earned stays. WHEEL SLOT opens the next slot of their emote wheel, OUTFIT SLOT (with the cosmetics) of their outfits. **GOLD SKINS** is at the end of the weapons.
- **MISSION** (on MATCH) gives the run a mission, ends its stage, feeds or breaks its drill, cracks the T-Rex's armor, makes
  Bravo's armor sure, or takes the mission off; RUN OVER ON A MISSION starts the run again on one, with its opening scene.
  STORY SCENES plays any boss's, CHESTS AND SHOPS gives what the run sells, and MONSTER TACTICS and MAP CRYSTALS are with
  the waves.
- **TRY ON YOURSELF** (on PLAYER, in the lobby) is always for you, whoever is picked: the tutorial, days away, run results,
  level rewards, achievements and titles again, the invite's gift, a market restock, the Starter Pack's time, the free
  trial, a champion's crown, KEEP SCORE, and counting as Premium, as Roblox Plus or as somewhere with no paid random items.
  KEEP SCORE is on MATCH too, with GO DOWN (down without ending the run).
- **LUCKY DAPS** (on MATCH, and on PLAYER in the lobby): DAP NOW has a copy of you dap you, SUPER, MEGA or PLAIN, with
  nobody else needed; NEXT DAP makes the next one with a player lucky for sure; A BOSS TO DAP brings one on to try them on.
- **Boss moves** (on MONSTERS, in a match): every move of each boss on a card of its own, made next by the boss up, and
  EXECUTION. **EQUIPMENT TRICKS** (on MATCH; on GEAR in the lobby, for the shooting range) sets off what you wear.
- What is pressed to be watched (a dap, a boss and its moves, a story scene, a trick) shuts the panel by itself.
- **PLAY AS** (on PLAYER) changes the class they play, in a run too: given first if it isn't theirs. The card of the class
  they play now says PLAYING.
- **Weapons and classes** are given at the LEVEL picked (6 is the top), lower than they have too, and a run going takes
  the new level at once. A class's card shows the level of its lowest ability.
- **ORDERS** has each of the player's ten daily and weekly orders on a card of its own.
- **ACHIEVEMENTS** (on PLAYER) finishes each one and pays it, with its Roblox badge, or takes it off their save. What it
  paid stays, and so does the badge: Roblox lets no game take a badge back. One whose goal they meet can't be taken, or
  it would come straight back and pay again.
- **PASSIVES** (on LOOT, in a match) sets what is added to each passive, as `passive` does, until they leave: a share in
  percent (50 is +50%), a count as it is. TAKE clears it; their cards, equipment and relics stay.
- **STORE** (OWNED in a match) gives every bundle, pass, slot and Gem pack for free. The player sees it as a gift from you.
- **NO COOLDOWNS** (HELP, in a match) makes abilities free and ready again at once, and the ultimate full again as soon as
  it ends, until they leave; COOLDOWNS BACK ends it.
- **CAREFUL** has KICK and BAN, with a reason the player reads, BAN BY NAME for somebody who left already, UNBAN by
  username, and RESET DATA.
- **ABUSE** is admin abuse: each thing is short, says who did it and ends by itself. WHERE sets it loose in this server or in
  every server of the game. Use it now and then: in the games that run it all the time, players stop caring for the rest.

Giving something that is kept (Gems, XP, owned weapons, classes, gear, potions) leaves the player you gave it to on the
leaderboards; anything that helps their run takes them off. Yours comes off either way.

## Everywhere

| Command | What it does |
| --- | --- |
| `imacheater` | Keep leaderboards, records, trophies, achievements and analytics on even with commands (again to stop) |
| `bench [words]` | Measure everything this place has on your device, one thing after another (every screen, ability, gun, monster, boss move, event, look), for an hour or so (the tutorial, every screen, card and reveal too): leave the game alone meanwhile. With words, only what is named with one of them: `bench "ability,screen/Shop"`; a word after `-` leaves out what holds it (`bench "screen,-admin"`), and one after `>` starts from there (`bench ">boss"`: a run the phone cut short goes on). Capitals, accents and spaces do not matter (`Paìnt / Crowd` is `paint/crowd`), and words that match nothing say so on the screen. `bench stop` ends it. Your class and looks are put back after. Read it with `tools/bench/bench.py` (performance/bench) |
| `analytics` | Print every analytics event in the server's output as it happens (again to stop). Using any other command stops your analytics, and the whole squad's for that run |
| `gems <amount> [who]` | Give Gems, saved |
| `level weapon\|class <name\|all> <1-6> [who]` | Own a weapon, or a class with every ability, at that level, lower than now too. A run going takes it at once (abilities keep their cooldowns) |
| `playas <class> [who]` | Play as a class from now on, in a run too, given first if it isn't theirs. In a run what they placed breaks and the ultimate's meter starts again |
| `xp <amount> [who]` | Give XP, saved (100 is a level) |
| `bring <who>` | Bring players to where you stand (moderators too). Somebody down, or held on a pad, in a pod or in a scene, stays there |
| `goto <who>` | Go to where a player stands (moderators too) |
| `gear give <piece\|all> [who]` | Give equipment |
| `gear cosmetic <cosmetic\|all> [who]` | Give a cosmetic and put it on |
| `gear clear` | Clear your equipment (GOOBER teaches the first boss piece again: `gear give Spider Legs`, then CHARACTER, EQUIPMENT) |
| `crown kills\|wave\|both\|donations\|clear` | Wear a champion's crown and aura (donations: the Money Aura alone) |
| `donate <robux>` | Studio only: donate as a tier's receipt would, into your save and onto TOP DONATORS, with the room's money show and your receipt, and the Donor Shades with the first |
| `achievements finish <name\|all>` | Finish an achievement (or all), with its notice in a match; its prizes come as the ORDERS screen's tab shows it (no badge) |
| `achievements unsee` / `achievements clear` | Play every finished one again on the tab's next look / forget them all |
| `emote give <emote\|all> [who]` / `emote slot [who]` / `emote clear` | Give emotes for good, open the wheel's next slot, or take back all but what the save earns |
| `emote luck <super\|mega>` | Your next dap comes out as that one |
| `emote dap <super\|mega\|plain>` | A copy of you runs in and daps you now, with nobody else needed: in a match its slow motion, its blast and what it does to a boss are a real one's |
| `gear slot [who]` | Open the next slot to save an outfit in, for good |
| `trick <roar\|shield\|stomp\|impale\|jar\|trophy\|goober\|crystals\|hatch\|horn\|hoard>` | Set off a worn piece's trick |
| `plus on\|off\|reset` | Count as a Roblox Plus member or not |
| `premium on\|off\|reset` | Count as Premium or not (AFK Gems) |
| `trial on\|off\|reset` | Count as on Roblox's own free trial of COLORS for this session, or not |
| `starterpack <seconds>\|clear` | How long your Starter Pack is still offered (its badge in the lobby, its card in the shop); `clear` forgets its clock (the badge shows its price instead), which starts again in the next lobby you load into after a match. Holding it already, `take offer` it first |
| `trials end\|clear` | End your free trial of COLORS (TRY on its card) now, its question coming in the lobby; `clear` also forgets it, so it can be tried again |
| `policy on\|off\|reset` | Paid random items off (on) or allowed (off) |
| `gift <thing> ... [who]` | Give something to keep: `weapon`, `class`, `gear` or `cosmetic` `<name\|all>`, `shards <type\|all> <amount>`, `potion <name\|all> <rarity\|random> <count>`, `order <daily\|weekly\|all> <place 1-5, or 0 for every one>` (finished and paid), `offer <name>` (a store bundle, pass or pack, shown as a gift from you), `achievement <name\|all>` (finished and paid as if earned, with its Roblox badge), `mission <mission\|all> <difficulty>` (open up to that difficulty whatever their level and bosses, the missions before it finished), `title <title\|all>`, `emote <emote\|all>`, `goldskins`, `everything` (every mission open to Hell, every weapon and class at the top level, all gear, cosmetics, gold skins, emotes, titles, passes and bundles with their Gems; not the champions' crowns and auras) |
| `take <thing> ... [who]` | Take it away: the same, and `gems <amount>` and `levels <count>`. `order` starts them over (what they paid is kept), `potion ... random` takes any rarity, `offer` takes what came in it too, not its Gems; a pass bought with Robux comes back when they rejoin; `achievement` keeps what it paid and its Roblox badge, and refuses one whose goal they meet; `mission <mission\|all>` starts it and every one after it over; `title` and `emote` take back what was given, never one earned |
| `resetdata <who>` | Delete their saved data and kick them: they rejoin as a new player, off the leaderboards. Receipts stay, and passes they bought on Roblox come back as they rejoin. Roblox keeps a save's old versions for 30 days |
| `visits <username> [count]` | What a player did the last times they played (3 visits, or `count`), and how they left each (Analytics.md). Here or gone; for one in a game on another server, `python3 tools/visits.py <username>` reads it |
| `savebackup <username> show\|clear` | A save repaired as it loaded (damaged, a backup kept in it; the player is told in the lobby and the server logs an error): what was wrong and which parts the backup holds that the save does not, here or gone; `clear` drops the backup once nothing more is to be put back |
| `savebackup <username> restore <part\|all>` | Put a part of the backup (as `show` names it), or all of it, back over what they hold now: what they did since in that part is lost; Entitlements, Receipts and GiftsOut are joined, never lost. A part whose backup is the damage itself (the wrong type) is refused: write a mended one with `set`. Refused while they are in a game on another server |
| `savebackup <username> set '<part>' '<json>'` | Write a value into their save by hand, here or gone: `part` a top-level key or a dotted path, quoted (`'Loadout.Owned.Pistol'`: unquoted, the console reads the dots as its own indexing), the value JSON in single quotes (`'1500'`, `'"Pistol"'`, `'{"Step":3}'`, `'null'` to drop an optional key). Checked as any write is: the type its key must hold, what a DataStore can hold |
| `savehealth` | How this server's saves (loads, repairs, writes, closes, mended writes) and leaderboards have gone since it started, and the last error of each |
| `kick <who> [reason]` | Kick a player, or several (moderators too), you included; never anybody ranked over you. Roblox filters the reason |
| `ban <who> <days> [reason]` | Ban from the whole game, on their other accounts too (0 days: for ever), and take them off every leaderboard; never you, nor anybody ranked over you. Not in Studio |
| `banuser <username> <days> [reason]` | Ban somebody by their username, here or gone already (0 days: for ever), and take them off every leaderboard; never you, nor anybody ranked over you. Not in Studio |
| `unban <username>` | Let a banned player back in (their leaderboard entries stay gone) |
| `unboard <username>` | Keep somebody off every leaderboard for good (a flag in their save, kept through `resetdata`), here or gone, without a ban; never anybody ranked over you. Their entries go at once (every period, its statue and crown here, other lobbies at their next read). With their save open on another server the flag waits: run it again once they leave |
| `reboard <username>` | Let somebody unboarded back onto the leaderboards, from their next join |
| `abuse <kind> [seconds] [here\|everywhere] [who]` | Admin abuse for a while: `disco`, `moon`, `gemrain` and `goldrain` (how much each player gets, in place of seconds) for everybody; `giant`, `tiny`, `speed`, `power` and `launch` for players. `goldrain` and `power` only in a match. `everywhere`: every server of the game |
| `abuse stop` | End all of it here |
| `announce "<text>" [here\|everywhere]` | Put your words across everybody's screen, filtered by Roblox, one a minute |
| `switch` | What is turned off live, as this server has it (Architecture.md, "Turning something off live") |
| `switch names <kind>` | The names a kind has: Weapons, Classes, Maps, Difficulties, Enemies, Bosses, Events, Relics, Upgrades, Potions, Equipment, Cosmetics, Products, Systems |
| `switch off <kind> "<name\|all>"` / `switch on <kind> "<name\|all>"` / `switch clear` | Studio only: try turning something off or on, for everybody in this server, as a live change would. The live config is not touched |
| `camera first\|third` | First or third person |
| `zoom free\|reset` | No zoom limits, or the place's |
| `freelook on\|off` | Stop the body turning, to look round it |
| `pseudo on\|off` | Every word in the pseudo-language (40% longer, accented), to see what leaves its space (UI.md, "Words in every language") |
| `clear` | Clear the console |
| `exit` | Close the console |

## Match (Game place)

| Command | What it does |
| --- | --- |
| `restart` | Start the run over from wave 1 |
| `wave <n>` | Jump to wave n, as a run killing fast stands there: a boss fallen every 20 waves before it, the waves since on the way to the next |
| `nextwave` | Open the next wave now |
| `deep <stage>` | The map after wave 20 for who stays (PlanDeep.md): the ground of stage 1 (after wave 20's boss) to 5 (after wave 100's) comes up now with the whole eruption, on the ground the stage before left, then its first wave's countdown runs. `0` is the map as it was, from wave 1. Only on the Spider Cave and the Fossil Dig, with the `Deep` switch on; refused during a rest or a scene. `wave <n>` past 20 stands you on that wave's ground at once, with no eruption; `boss crystalgiant` brings a giant with his own wave's health, and he needs the great pool: `wave 40`, then `boss due` |
| `win` | Extract the whole squad now |
| `rest` | Open the rest after a boss now (a drop pod by each player) |
| `tutorial on\|off` / `tutorial scene <n>` | `on`: the run starts over as the tutorial's (TutorialService): everything of the run cleared, your body fresh, parked off the map and unhurtable, and the intro in place of the pods' arrival (the station, the fall through space under the meteors, the landing, which raises a ring of the dead where it lands and kills it for real, paid to you), then its story with no waves (PlanTutorial.md section 3: the Decoy, the first weapon and the first wave, the scan, Bravo in their crystals, the stand, the T-Rex and the Cannon, the shard, one pod, the escape and its results), each beat moving on by itself if not played; the end turns the tutorial off and sends you home (Studio: an ordinary run starts). `off`: the run starts over as an ordinary one. `scene <n>` starts it over the same way from one of its 13 numbered scenes (PlanTutorial.md, "The scenes, numbered"): 1 to 7 run the intro on to the scene's start in a frame (its lines unsaid, the sounds and bursts it set off settled); 8 starts the story at the scan, 9 at the stand's end (the T-Rex's intro, then his charge), 10 the same with the Cannon called at once, 11 to 13 the escape from the scene's start; past the intro the guns are bought, the minigun given and Bravo lit as by then |
| `lessons` / `lessons off` | The HUD as in a player's first run, from now: GOOBER tells of the next gun once the Gold has covered it 10 s, and the Gold packs wait for wave 6 (HudController/Lessons); `off` ends it. On your client alone |
| `station play [seconds]\|look\|scenes` | The tutorial's intro on your client alone (StationController): `play` plays it with you as the commander (the station's scene, the fall, the landing in front of you; nobody raised or killed), `play <seconds>` holds it still that far in (again with a later number while held: on to that), `look` flies round the station (WASD, Q, E, right mouse); again to leave. `scenes` shows or hides the tutorial's scene number and seconds into it in the screen's corner while any of its scenes plays (on in Studio; PlanTutorial.md, "The scenes, numbered") |
| `pause enemies\|spawns\|all\|reset` | Toggle a pause |
| `timescale <scale>` / `timescale reset` | Speed the match up or down |
| `tactics normal\|hard\|nightmare\|hell` | Make the crowd hunt as cleverly as that difficulty does (timed swings, cutting runners off, aiming ahead and covering escapes), the run's own difficulty and records left as they were |
| `boss <name>` | Bring a boss on; `boss fall` kills the one up, a giant too, with its ending; `boss due` fills the run's own boss's bar, and he comes as he would in play, once nothing holds him; `boss broken` and `boss crystal` are the T-Rex of Rescue Bravo and of Defeat the T-Rex, `boss redqueen` Guard the Drill's. A Queen comes in her scene the first time in a run and in the Spider Cave alone, else in her Intro. Refused while a scene plays (the pods' arrival too) |
| `bossmove <move>` | Make the boss do a move next; refused with no boss up that has it |
| `execute` | Die to the boss to see its execution |
| `enemy spawn <name> [amount] [random]` | Spawn enemies round you (`true`: anywhere) |
| `enemy clear` | Remove every enemy |
| `horde <amount>` | Monsters of every kind climb out all over the map at once, the same ones on the same floors every time (the benchmark compares them) |
| `nuke` | Blow up every monster, bosses too: the Nuke All without buying it |
| `nav show [radius]` / `nav hide` | Draw the way enemies walk to you |
| `nav stats` / `nav rebuild` | Nav grid numbers, flood every field again |
| `weapon give <name> [who]` (or `weapon hold`) | Put a weapon in a player's hands, until they buy their next one |
| `gold <amount> [who]` | Give run Gold (below 0 takes it) |
| `goldpack <amount> [who]` | Give a Gold pack with its show |
| `event gold\|gem\|totem\|hunt\|meteor\|drill\|potato\|boulder\|siege\|crusher` | Start a run event now, as a wave brings it: a Gold or Gem Enemy, the Cursed Totem, the treasure hunt, the meteor shower, the Gem Drill, the Hot Potato (from the console it comes for one player too: its blast then spares them), the Boulder Run, the Crystal Siege, or the Crusher. A refusal says why (an event running, the pod, too few standing) |
| `event clear` | End the event running now, as a boss's wave does (what it paid is kept), so another can be started |
| `mission crystals`, `mission drill`, `mission trex` | Give the run a mission now (PlanMissions.md), its own bosses with it: its first stage comes as soon as no boss is out; the pods still come after every boss, and going home before it is done leaves its prize behind |
| `mission next` | End the stage on as done (it pays nobody), or let the next one come now |
| `mission clear` | Take the mission off: the run is the waves alone again |
| `mission armor` | Your next completed mission gives a piece of Bravo's armor you lack for sure (it is rolled as the pod takes you home) |
| `mission fuel`, `mission down` | Guard the Drill: one cell of fuel for the drill standing, or break it down now |
| `mission crack` | Defeat the T-Rex: the piece of armor he is out with cracks (it pays nobody), or while he is up as the boss, his next piece breaks off. `mission next` brings his next ambush |
| `mission scene <name>` | Play a story scene now, whatever mission the run has, and change nothing of the run: `brokenopening`, `brokenentrance`, `brokenending`, `crystalopening`, `crystalentrance`, `crystaldeath`; on the Spider Cave alone `queenopening`, `queenentrance`, `queenending`, `redopening`, `redentrance`, `redending`. One not fetched ahead waits for its pictures and sounds in black first, 4 s at most |
| `siege <crystals>` | Give yourself this many crystals in the Crystal Siege standing and end it now as held, to see a prize step and its chest: 12 a Wooden Chest, 28 Rare, 50 Epic, 80 Legendary |
| `loaner [weapon]` / `loaner next` | GOOBER's loaner for you now, the one he has for you or the weapon named (`loaner lasercannon`; the wave they come on stays), or everybody's, as their wave brings them. A refusal says why (a boss, a rest, a scene, a weapon already yours) |
| `bots <0-3> [bravo]` | The party's bots for the run going on, in place of any there are: the friends you play with the most, or recruits with none left; with no friends at all, Bravo's four among the recruits once you freed them (what ADD BOT in the lobby draws). 0 sends them away; `bots 3 bravo` brings Bravo's own, freed or not |
| `pad <climb\|buy>` | The weapon pads: move your offer on to the next better weapon, or give you the one offered as if you had paid for it (WeaponPadService) |
| `shop <chest\|charge>` | The trader robot's stall (it comes with `rest`): give you the Mythic Chest as if you had paid for it, or a random ability under your Gold, a copy of one you hold stacking on it, three different ones at most (StallService, AbilityService) |
| `chest [grade] [true]` | Put a chest for sale on the map now (1 Wooden, 2 Rare, 3 Epic, 4 Legendary; none rolls it as the map does), somewhere on the map or, with `true`, in front of you (ChestsService) |
| `ult [who]` | Fill the ultimate |
| `cooldowns off\|on [who]` | `off`: abilities cost nothing and are ready again at once, and the ultimate is full again as soon as it ends, until they leave. `on`: as normal |
| `god [who] [on\|off]` | God mode on, off, or (neither said) the other one |
| `heal [who]` | Heal to full |
| `kill [who]` | Down a player |
| `newcomer` / `newcomer off` | This run as one of your first 3: softer waves 3 to 9 from the next wave and one free revive once nobody stands (`NewcomerCore`) |
| `killtest` | Go down without ending the run |
| `revive [who]` | Revive a downed player; under the results (the squad wiped), the bought REVIVE: the whole squad back up, a blast out of each body |
| `upgrade [who] [hands]` | Owe hands of upgrade cards (1 to 10) and call the upgrade pod down |
| `pod clear` | Clear the upgrade pod: the hands on it picked at random (as its time running out does) and it sent off; a pod due is not called (its hands stay owed) |
| `relic give <name\|random> [copies] [who]` | Give relics (`random`: rolled as the treasure hunt's chest does), each flying in with its show |
| `relic take <name> [who]` / `relic clear [who]` | Take a relic, or every relic |
| `stat set <name> [value] [who]` / `stat clear [who]` | Set or clear run upgrades |
| `passive <name\|all> <value> [who]` | Add to a passive until they leave (`0` takes it off, `passive all 0` takes off every one). It also changes what their client works out: cooldowns, walk speed, fire rate |
| `debuff <name> [strength] [radius]` | Debuff enemies near you |
| `order [daily\|weekly\|all] [who]` | Complete orders and pay them |

## Lobby

| Command | What it does |
| --- | --- |
| `weapon give <weapon\|all> [who]` / `weapon clear` | Give weapons for good, or clear yours |
| `weapon skin <weapon> [look]` | Own and hold a weapon skin |
| `classes give <class\|all> [who]` / `classes clear` | Give classes at the top level, or clear yours (playing one is `playas`) |
| `unlock all [who]` / `unlock clear` | Unlock everything, or clear yours |
| `order [daily\|weekly\|all] [who]` | Complete orders and pay them (the screen replays them) |
| `maps unlock\|lock <map\|all>` | Unlock or lock maps |
| `maps bosskills <map> <amount>` | Set a map's boss kills |
| `difficulty <mission\|all> <difficulty>` | Open a mission's difficulties up to that one and shut the rest; their unlocks play again on the mission map |
| `story done <mission\|all>` | Finish that mission and every one before it, goal and boss (so Hard opens too): what the next one asks for |
| `story buy <mission>` | Open it before its level, as paying for it does (its product need not exist). On the map, its unlock plays |
| `story clear` | No mission finished, bought or seen open: the story starts over |
| `levels set <level>` | Set your level |
| `levels pass` | Give or take the premium pass |
| `levels reset` | Unclaim every level reward |
| `box <action> [count] [box]` | A cosmetic box with no screen, by the real rules, kept from players or not: `open` up to 10 and read what came out, `snacks` gives BOX SNACKS as a free prize does, `show` its counts, `clear` starts it over (its counts, the snacks, everything it gives) |
| `comeback <days> [day]` | Come back as after that many days away, on that day of the daily streak: WELCOME BACK opens once nothing covers the lobby (3 days or more; the 14 days between two gifts are forgotten) |
| `tutorial on` / `tutorial off` / `tutorial run` / `tutorial results` (the Lobby's) | Play the tutorial's lobby part again, a made-up tutorial's results first, then from its first gift: your Revolver, your Decoy's levels and your daily rewards go back to a new player's, everything else is kept / end it / all of it as a new player has it: sent to its run at once, then back here for the gifts / only a made-up tutorial's results, with the squad's photo to share, nothing of yours changed (the admin panel's TUTORIAL, ONLY ITS RESULTS, on a phone). The run itself is the Game place's `tutorial` |
| `titles give <title\|all> [who]` | Own a title without its goal (its name without spaces: `armyofone`) |
| `titles new` / `titles clear` | Make every owned title NEW and its toast due again (it plays next visit) / take back every title given, seen and worn |
| `index discover\|forget <name\|enemies\|potions\|events\|relics\|passives\|all> [who]` | Discover or forget index entries (an event: met; a relic or a passive: found once) |
| `index replay [who]` | Replay the reveals |
| `index unclaim [who]` | Forget the prizes paid: each page pays again as it is looked at |
| `index kills <enemy> <amount> [who]` | Set an enemy's kills |
| `potions shards <amount> [type\|all] [who]` | Give shards (the lab's and the black market's currency): basic, fast, explosive, heavy, armored, magic, boss |
| `market [show]` | Print the black market's half hour and your six cocoons |
| `market restock` | Roll yourself a restock, free (she spins it in while you are in her legs) |
| `market window <offset>` | Sell the stock of another half hour, for everybody in this server (0: back to now) |
| `market clear` | Drop your restock |
| `potions give <potion\|all> [rarity] [count] [who]` | Give potions |
| `potions brews` / `potions slot` / `potions clear` | Today's brews, the Gems slot, empty the lab (GOOBER teaches the first brew again) |
| `invite friend\|gift <userId>` | Fake a friend joining by invite (an id, or `@Name` of somebody here) |
| `invite offer` / `invite clear` | Show the gift toast, clear invites |
| `results <1-4> [movement]` | Show results of a made-up run. `movement`: everybody in `glide`, `wingflight`, `broomride`, `stampede` or `toadride`, `mix` (a different one each), or `none`; left out, you in your own and the rest walking |
