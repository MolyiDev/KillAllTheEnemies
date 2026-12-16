# Console commands

Open the console with the backquote key (`` ` ``). Every
argument suggests what it takes: Up and Down pick, Tab writes it in. `who` means: a player's name or display name (or its
start, with or without the @), several parted by commas in quotes (`"@A,@B"`), `all`, or you if left out. A start that
fits two players is refused.

**Using a server command takes your run off the leaderboards** (no kills or wave posted, no record, trophy or NEW
BEST, achievement or badge), and silences the analytics: the whole squad's for that run, yours until you leave the server.
The console says so the first time. Commands aimed at other players take their runs off too. `analytics`, `announce`, `ban`,
`imacheater`, `kick`, `nav`, `resetdata`, `switch`, `titles` and `unban` don't count.
`imacheater` turns all of it back on, whatever you use.

## The admin panel

The same commands to press instead of type, for everybody who gets the console: the badge at the top left, after SQUAD in
a match and alone in the lobby. Pick players on the left, a card in the middle, how much on the right, and press the
button. It says what it will do, and why when it can't; a red one may have to be pressed twice. A moderator sees only what
a moderator may do (BRING, GO TO, KICK).

- **Pick one player and the panel shows what they have**: the PLAYER tab opens on their level, Gems, missions, weapons,
  classes, gear, cosmetics and potions (press one to see the list), and every card says how much of it they have.
- **GIVE and TAKE**, beside the search, turns every card round: TAKE takes Gems, levels, shards, potions, weapons, classes,
  gear, cosmetics, bundles and passes away, and starts missions over. It goes back to GIVE when the panel shuts.
- **MISSIONS** has each of the player's ten missions on a card of its own.
- **STORE** (OWNED in a match) gives every bundle, pass, slot and Gem pack for free. The player sees it as a gift from you.
- **CAREFUL** has KICK and BAN, with a reason the player reads, UNBAN by username, and RESET DATA.
- **ABUSE** is admin abuse: each thing is short, says who did it and ends by itself. WHERE sets it loose in this server or in
  every server of the game. Use it now and then: in the games that run it all the time, players stop caring for the rest.

Giving something that is kept (Gems, XP, owned weapons, classes, gear, potions) leaves the player you gave it to on the
leaderboards; anything that helps their run takes them off. Yours comes off either way.

## Everywhere

| Command | What it does |
| --- | --- |
| `imacheater` | Keep leaderboards, records, trophies, achievements and analytics on even with commands (again to stop) |
| `analytics` | Print every analytics event in the server's output as it happens (again to stop). Using any other command stops your analytics, and the whole squad's for that run |
| `gems <amount> [who]` | Give Gems, saved |
| `xp <amount> [who]` | Give XP, saved (100 is a level) |
| `bring <who>` | Bring players to where you stand (moderators too). Somebody down, or held on a pad, in a pod or in a scene, stays there |
| `goto <who>` | Go to where a player stands (moderators too) |
| `gear give <piece\|all> [who]` | Give equipment |
| `gear cosmetic <cosmetic\|all> [who]` | Give a cosmetic and put it on |
| `gear clear` | Clear your equipment |
| `crown kills\|wave\|both\|clear` | Wear a champion's crown and aura |
| `achievements finish <name\|all>` | Finish an achievement (or all) and pay it, with its notice in a match or its moment on the MISSIONS screen's tab (no badge) |
| `achievements unsee` / `achievements clear` | Play every finished one again on the tab's next look / forget them all |
| `trick <roar\|shield\|stomp\|impale\|jar\|trophy>` | Set off a worn piece's trick |
| `plus on\|off\|reset` | Count as a Roblox Plus member or not |
| `premium on\|off\|reset` | Count as Premium or not (AFK Gems) |
| `policy on\|off\|reset` | Paid random items off (on) or allowed (off) |
| `gift <thing> ... [who]` | Give something to keep: `weapon`, `class`, `gear` or `cosmetic` `<name\|all>`, `shards <type\|all> <amount>`, `potion <name\|all> <rarity\|random> <count>`, `mission <daily\|weekly\|all> <place 1-5, or 0 for every one>` (finished and paid), `offer <name>` (a store bundle, pass or pack, shown as a gift from you) |
| `take <thing> ... [who]` | Take it away: the same, and `gems <amount>` and `levels <count>`. `mission` starts them over (what they paid is kept), `potion ... random` takes any rarity, `offer` takes what came in it too, not its Gems; a pass bought with Robux comes back when they rejoin |
| `resetdata <who>` | Delete their saved data and kick them: they rejoin as a new player, off the leaderboards. Receipts stay, and passes they bought on Roblox come back as they rejoin. Roblox keeps a save's old versions for 30 days |
| `kick <who> [reason]` | Kick a player, or several (moderators too), you included; never anybody ranked over you. Roblox filters the reason |
| `ban <who> <days> [reason]` | Ban from the whole game, on their other accounts too (0 days: for ever); never you, nor anybody ranked over you. Not in Studio |
| `unban <username>` | Let a banned player back in |
| `abuse <kind> [seconds] [here\|everywhere] [who]` | Admin abuse for a while: `disco`, `moon`, `gemrain` and `goldrain` (how much each player gets, in place of seconds) for everybody; `giant`, `tiny`, `speed`, `power` and `launch` for players. `goldrain` and `power` only in a match. `everywhere`: every server of the game |
| `abuse stop` | End all of it here |
| `announce "<text>" [here\|everywhere]` | Put your words across everybody's screen, filtered by Roblox, one a minute |
| `switch` | What is turned off live, as this server has it (Architecture.md, "Turning something off live") |
| `switch names <kind>` | The names a kind has: Weapons, Classes, Maps, Difficulties, Enemies, Bosses, Events, Relics, Upgrades, Potions, Equipment, Cosmetics, Products, Systems |
| `switch off <kind> "<name\|all>"` / `switch on <kind> "<name\|all>"` / `switch clear` | Studio only: try turning something off or on, for everybody in this server, as a live change would. The live config is not touched |
| `camera first\|third` | First or third person |
| `zoom free\|reset` | No zoom limits, or the place's |
| `freelook on\|off` | Stop the body turning, to look round it |
| `clear` | Clear the console |
| `exit` | Close the console |

## Match (Game place)

| Command | What it does |
| --- | --- |
| `restart` | Start the run over from wave 1 |
| `wave <n>` | Jump to wave n |
| `nextwave` | Open the next wave now |
| `win` | Extract the whole squad now |
| `rest` | Open the rest after a boss now (a drop pod by each player) |
| `pause enemies\|spawns\|all\|reset` | Toggle a pause |
| `timescale <scale>` / `timescale reset` | Speed the match up or down |
| `tactics normal\|hard\|nightmare\|hell` | Make the crowd hunt as cleverly as that difficulty does (timed swings, cutting runners off, aiming ahead and covering escapes), the run's own difficulty and records left as they were |
| `boss <name>` | Bring a boss on |
| `bossmove <move>` | Make the boss do a move next |
| `execute` | Die to the boss to see its execution |
| `enemy spawn <name> [amount] [random]` | Spawn enemies round you (`true`: anywhere) |
| `enemy clear` | Remove every enemy |
| `horde <amount>` | Monsters of every kind climb out all over the map at once |
| `nuke` | Blow up every monster, bosses too: the Nuke All without buying it |
| `nav show [radius]` / `nav hide` | Draw the way enemies walk to you |
| `nav stats` / `nav rebuild` | Nav grid numbers, flood every field again |
| `weapon give <name> [who]` (or `weapon hold`) | Put a weapon in a player's hands, until they buy their next one |
| `gold <amount> [who]` | Give run Gold (below 0 takes it) |
| `goldpack <amount> [who]` | Give a Gold pack with its show |
| `event gold\|gem\|totem\|hunt\|meteor\|drill\|potato\|boulder\|siege\|crusher` | Start a run event now, as a wave brings it: a Gold or Gem Enemy, the Cursed Totem, the treasure hunt, the meteor shower, the Gem Drill, the Hot Potato (from the console it comes for one player too: its blast then spares them), the Boulder Run, the Crystal Siege, or the Crusher. A refusal says why (an event running, the pod, too few standing) |
| `event clear` | End the event running now, as a boss's wave does (what it paid is kept), so another can be started |
| `siege <crystals>` | Give yourself this many crystals in the Crystal Siege standing and end it now as held, to see a prize step and its chest: 12 a Wooden Chest, 28 Rare, 50 Epic, 80 Legendary |
| `pad <climb\|buy>` | The weapon pads: move your offer on to the next better weapon, or give you the one offered as if you had paid for it (WeaponPadService) |
| `chest [grade] [here]` | Put a chest for sale on the map now (1 Wooden, 2 Rare, 3 Epic, 4 Legendary; none rolls it as the map does), somewhere on the map or, with `here`, in front of you (ChestsService) |
| `ult [who]` | Fill the ultimate |
| `god [who] [on\|off]` | God mode on, off, or (neither said) the other one |
| `heal [who]` | Heal to full |
| `kill [who]` | Down a player |
| `killtest` | Go down without ending the run |
| `revive [who]` | Revive a downed player |
| `upgrade [who] [hands]` | Owe hands of upgrade cards (1 to 10) and call the upgrade pod down |
| `pod clear` | Clear the upgrade pod: the hands on it picked at random (as its time running out does) and it sent off; a pod due is not called (its hands stay owed) |
| `relic give <name\|random> [copies] [who]` | Give relics (`random`: rolled as the treasure hunt's chest does), each flying in with its show |
| `relic take <name> [who]` / `relic clear [who]` | Take a relic, or every relic |
| `stat set <name> [value] [who]` / `stat clear [who]` | Set or clear run upgrades |
| `passive <name\|all> <value> [who]` | Add to a passive until they leave (`0` takes it off, `passive all 0` takes off every one). It also changes what their client works out: cooldowns, walk speed, fire rate |
| `debuff <name> [strength] [radius]` | Debuff enemies near you |
| `quest [daily\|weekly\|all] [who]` | Complete missions and pay them |

## Lobby

| Command | What it does |
| --- | --- |
| `weapon give <weapon\|all> [who]` / `weapon clear` | Give weapons for good, or clear yours |
| `weapon skin <weapon> [look]` | Own and hold a weapon skin |
| `classes give <class\|all> [who]` / `classes pick <class>` / `classes clear` | Give classes, or play or clear yours |
| `unlock all [who]` / `unlock clear` | Unlock everything, or clear yours |
| `quest [daily\|weekly\|all] [who]` | Complete missions and pay them (the screen replays them) |
| `maps unlock\|lock <map\|all>` | Unlock or lock maps |
| `maps replay` | Replay map unlocks |
| `maps bosskills <map> <amount>` | Set a map's boss kills |
| `levels set <level>` | Set your level |
| `levels pass` | Give or take the premium pass |
| `levels reset` | Unclaim every level reward |
| `titles give <title\|all> [who]` | Own a title without its goal (its name without spaces: `armyofone`) |
| `titles new` / `titles clear` | Make every owned title NEW again (its toast plays next visit) / take back every title given, seen and worn |
| `index discover\|forget <name\|enemies\|potions\|events\|relics\|all>` | Discover or forget index entries (an event: met; a relic: found once) |
| `index replay` | Replay the reveals |
| `index kills <enemy> <amount>` | Set an enemy's kills |
| `potions shards <amount> [type\|all] [who]` | Give shards (the lab's and the black market's currency): basic, fast, explosive, heavy, armored, magic, boss |
| `market [show]` | Print the black market's half hour and your six cocoons |
| `market restock` | Roll yourself a restock, free (she spins it in while you are in her legs) |
| `market window <offset>` | Sell the stock of another half hour, for everybody in this server (0: back to now) |
| `market clear` | Drop your restock |
| `potions give <potion\|all> [rarity] [count] [who]` | Give potions |
| `potions brews` / `potions slot` / `potions clear` | Today's brews, the Gems slot, empty the lab |
| `invite friend\|gift <userId>` | Fake a friend joining by invite (an id, or `@Name` of somebody here) |
| `invite offer` / `invite clear` | Show the gift toast, clear invites |
| `results <1-4>` | Show results of a made-up run |
