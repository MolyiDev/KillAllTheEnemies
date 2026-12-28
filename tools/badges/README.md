# The achievements' badges

Each achievement (`AchievementsCore`) has a Roblox badge. The game gives it as the achievement is finished
(`BadgesService`), by the id in `EBadges.luau`; 0 is one not made yet, passed over, and given in the lobby to whoever
already earned it once it exists.

1. `python3 Assets/ui/achievements/badges/build.py` draws the icons (512 x 512; Roblox crops them to a circle) and the
   sheets in `Assets/ui/achievements/preview/`.
2. `python3 tools/badges/catalog.py` writes `catalog.json` from the game's own list: names, descriptions, icons, in the
   order they are to be made.
3. `python3 tools/badges/publish.py` says what is left and what it costs. It makes nothing without `--create`, and
   never spends more than `--max-cost` (0 unless given). **Making a badge is for the user to say yes to.**
   The same run puts right any badge there whose words the game has changed (`catalog.json` against Roblox): EXTINCT is the
   first (the user's yes, 2026-12-24). Its picture goes through an endpoint whose page could not be read; it took EXTINCT's
   (2026-12-24). Refused, the run says to change it by hand and goes on.
   `--pictures BabySteps SquadGoals` puts only those badges' pictures on again, for a new icon with the same words (free).

Roblox's rules (its docs and its badges announcement of 2026-12-10, read 2026-12-16):

- 5 badges a day (UTC) are free for a game, each one past them 100 Robux, with an icon or without one: without, a badge
  wears a default picture, so there is nothing to gain by making them before the icons are approved.
- A name holds 50 characters, a description 1,000; both, and the icon, go through moderation (a name it refuses is a
  403, and costs nothing).
- **There are no hidden badges**: every enabled one's name and picture show on the game's page from the start. A secret
  achievement's badge tells only its hint there.
- A new badge goes to the end of the page's list, so the order they are made in is the order they show in, easy first.
  Up to 50 a save can be moved on Creator Hub (Engagement > Badges > Reorder).
- A name or a description can be changed later, on Creator Hub or through Open Cloud
  (`PATCH /legacy-badges/v1/badges/<id>`), and the icon on Creator Hub: none of it costs anything.

Publish a new version of both places after ids were written: the ids are in the code. Then watch Creator Hub's
Monitoring > Badge Service for a day: `AlreadyAwarded`, `TooManyRequests` and `InvalidBadgeId` should stay near none.
