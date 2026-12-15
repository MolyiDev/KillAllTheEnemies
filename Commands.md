# Console commands

Open the console with the backquote key (`` ` ``). `who` means: a player's name, `all`, or you if left out.

**Using a server command takes your run off the leaderboards** (no kills or wave posted, no record, trophy or NEW
BEST). Commands aimed at other players take their runs off too. `imacheater`, `kick`, `nav` and `titles` don't count.
`imacheater` lets your run count anyway.

## Everywhere

| Command | What it does |
| --- | --- |
| `imacheater` | Let your run onto the leaderboards even with commands (again to stop) |
| `gear give <piece\|all>` | Give equipment |
| `gear cosmetic <cosmetic\|all>` | Own and wear a cosmetic |
| `gear clear` | Clear your equipment |
| `crown kills\|wave\|both\|clear` | Wear a champion's crown and aura |
| `trick <roar\|shield\|stomp\|impale\|jar\|trophy>` | Set off a worn piece's trick |
| `plus on\|off\|reset` | Count as a Roblox Plus member or not |
| `premium on\|off\|reset` | Count as Premium or not (AFK Gems) |
| `policy on\|off\|reset` | Paid random items off (on) or allowed (off) |
| `kick <who> [reason]` | Kick a player (moderators too) |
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
| `nav show [radius]` / `nav hide` | Draw the way enemies walk to you |
| `nav stats` / `nav rebuild` | Nav grid numbers, flood every field again |
| `weapon hold <name>` | Hold a weapon |
| `gold <amount>` | Give run Gold |
| `goldpack <amount>` | Get a Gold pack with its show |
| `event gold\|gem\|totem\|hunt\|meteor\|drill\|potato\|boulder\|siege\|crusher` | Start a run event now, as a wave brings it: a Gold or Gem Enemy, the Cursed Totem, the treasure hunt, the meteor shower, the Gem Drill, the Hot Potato (from the console it comes for one player too: its blast then spares them), the Boulder Run, the Crystal Siege, or the Crusher. A refusal says why (an event running, the pod, too few standing) |
| `event clear` | End the event running now, as a boss's wave does (what it paid is kept), so another can be started |
| `siege <crystals>` | Give yourself this many crystals in the Crystal Siege standing and end it now as held, to see a prize step and its chest: 12 a Wooden Chest, 28 Rare, 50 Epic, 80 Legendary |
| `chest [grade] [here]` | Put a chest for sale on the map now (1 Wooden, 2 Rare, 3 Epic, 4 Legendary; none rolls it as the map does), somewhere on the map or, with `here`, in front of you (ChestsService) |
| `ult` | Fill your ultimate |
| `god` | Toggle god mode |
| `heal [who]` | Heal to full |
| `kill [who]` | Down a player |
| `killtest` | Go down without ending the run |
| `revive [who]` | Revive a downed player |
| `upgrade` | Owe a hand of upgrade cards and call the upgrade pod down |
| `pod clear` | Clear the upgrade pod: the hands on it picked at random (as its time running out does) and it sent off; a pod due is not called (its hands stay owed) |
| `relic give <name\|random> [copies] [who]` | Give relics (`random`: rolled as the treasure hunt's chest does), each flying in with its show |
| `relic take <name> [who]` / `relic clear [who]` | Take a relic, or every relic |
| `stat set <name> [value] [who]` / `stat clear [who]` | Set or clear run upgrades |
| `passive <name> <value> [who]` | Add to a passive |
| `debuff <name> [strength] [radius]` | Debuff enemies near you |
| `quest [daily\|weekly\|all]` | Complete missions and pay them |

## Lobby

| Command | What it does |
| --- | --- |
| `gems <amount>` | Give Gems |
| `weapon give <weapon\|all>` / `weapon clear` | Give or clear weapons |
| `weapon skin <weapon> [look]` | Own and hold a weapon skin |
| `classes give <class\|all>` / `classes pick <class>` / `classes clear` | Give, play or clear classes |
| `unlock all\|clear` | Unlock or clear everything |
| `quest [daily\|weekly\|all]` | Complete missions and pay them (the screen replays them) |
| `maps unlock\|lock <map\|all>` | Unlock or lock maps |
| `maps replay` | Replay map unlocks |
| `maps bosskills <map> <amount>` | Set a map's boss kills |
| `levels set <level>` | Set your level |
| `levels pass` | Give or take the premium pass |
| `levels reset` | Unclaim every level reward |
| `titles give <title\|all>` | Own a title without its goal (its name without spaces: `armyofone`) |
| `titles new` / `titles clear` | Make every owned title NEW again (its toast plays next visit) / take back every title given, seen and worn |
| `index discover\|forget <name\|enemies\|potions\|events\|relics\|all>` | Discover or forget index entries (an event: met; a relic: found once) |
| `index replay` | Replay the reveals |
| `index kills <enemy> <amount>` | Set an enemy's kills |
| `potions shards <amount> [type\|all]` | Give shards (the lab's and the black market's currency): basic, fast, explosive, heavy, armored, magic, boss |
| `market` | Print the black market's half hour and your six cocoons |
| `market restock` | Roll yourself a restock, free |
| `market window <offset>` | Sell the stock of another half hour, for everybody in this server (0: back to now) |
| `market clear` | Drop your restock |
| `potions give <potion\|all> [rarity] [count]` | Give potions |
| `potions brews` / `potions slot` / `potions clear` | Today's brews, the Gems slot, empty the lab |
| `invite friend\|gift <userId>` | Fake a friend joining by invite |
| `invite offer` / `invite clear` | Show the gift toast, clear invites |
| `results <1-4>` | Show results of a made-up run |
