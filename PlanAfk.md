# AFK milestones

The AFK world (`AfkCore`, `AfkService`, `AfkController`; Balance.md section 13) pays Gems and XP every minute. This plan
adds milestones on top: a short ladder that starts again every day and a long one counted over every hour a player has
ever spent there. Agreed with the user on 2026-12-08; nothing is built yet.

## 1. What the user decided

- The short ladder **starts again every day** (a UTC day, as the daily rewards' `DailyRewardsCore.Today`), never once
  per visit: the move to another server every 19 minutes blurs where a visit ends.
- **100 h of AFK gives VIP** (the pass, `Entitlements.Vip`). An AFK-only cosmetic there was turned down: "super bad
  for 100h". A step that far away needs a prize that big.
- **200 h gives a weapon only the AFK world gives.**
- **Chests of skins** come from the ladders; the skins are added later.
- The user's first numbers (200 Gems at 15 min, 200 at 30 min, 400 at 1 h) paid more than an hour of waves, so the
  short ladder was cut to about a quarter (section 2). Balance.md's rule stands: AFK is never worth more than playing.

## 2. The daily ladder

| AFK time today | Pays |
| --- | --- |
| 15 min | 50 Gems |
| 30 min | 50 Gems |
| 1 h | 100 Gems |
| 2 h | 150 Gems |
| 4 h | 250 Gems + a chest |

600 Gems a day in all. Against playing (Balance.md section 13: about 860 Gems an hour of waves, 120 an hour of AFK):
the first hour of AFK pays 120 + 200 = 320, and four hours 480 + 600 = 1,080, about 270 an hour. Still well under
playing, and in line with the daily rewards (50 to 1,500 Gems a day). Premium doubles the minute's pay only, not a
milestone's.

## 3. The lifetime ladder

| AFK time, all time | Gives |
| --- | --- |
| 10 h | a chest |
| 24 h | **open**: a chest, or something of its own |
| 50 h | a bigger chest |
| 100 h | VIP (a player who owns it already gets Gems instead, as the SCAR does: **open**, how many) |
| 200 h | the AFK weapon (section 5) |

There is always a next step in reach: the gap from the daily ladder's 4 h to 100 h had nothing in it.

## 4. Counting time (the rules that keep it honest)

- **Counted on the server, saved in the profile.** The session totals a rejoin carries ride the client's teleport data
  and are only shown (Balance.md section 13: no reward is ever read from them). The profile gets a new table, e.g.
  `TProfile.Afk = { Day, TodaySeconds, TotalSeconds, Given }`: the UTC day `TodaySeconds` belongs to, the two counts,
  and the lifetime steps already given, by Name (never by index: a step added or moved later must not give twice or
  skip). The daily steps are read straight off `TodaySeconds` against the day's start, so they need no list of their own.
- **Written with the minute's payout**, in the same `DatabaseService.Update` (`AfkService`'s payout): never a write a
  tick. The time added is the interval just paid, so a server that stalls cannot count more than it paid for.
- Counted only in the AFK world and only once the profile is loaded, as the payout is. A new UTC day (in the middle of
  a session too) sets `TodaySeconds` to 0 and the daily ladder starts again.
- A step is given as it is crossed (no claim button), and flies into the HUD as the minute's payout does
  (`AfkController`'s flights).
- A new profile field is a schema change: once the game is live it needs a `DatabaseService` migration.

## 5. The AFK weapon

- A flag on the gun as the other kept guns have (`TGun.IsAfkPrize`, beside `IsDailyPrize` and `IsFreeReward`): never
  sold for Gems (`LoadoutService`, `ShopCore`'s asserts) and the weapons screen's bottom slab saying how it is got
  ("AFK 200 h", `WeaponsController/Parts`).
- It fits its tier and reads as a fun special, never stronger than the paid guns there, or it becomes the gun to farm.
- **Open**: which gun. One idea is a pillow launcher, after the AFK world's floating beds.

## 6. Chests

- **Open**: what a chest holds until skins exist (Gems, or kept unopened until they do), and where it is opened.
- A chest that only the AFK ladders give is not a paid random item. **If Gems can ever buy one**, Roblox's paid random
  items rules apply (Gems are bought with Robux): the chest then needs the same region check as the gacha.
- A skin already owned pays Gems instead.

## 7. The panel

The AFK panel (`AfkController/Panel`) already shows the session and a bar to the next payout. It also needs the next
milestone of each ladder with a bar to it. Story: `tools/uimatt/Afk.story.luau`.

## 8. Still open

- The 24 h step, and the Gems for a player who already owns VIP at 100 h.
- The AFK weapon.
- What a chest holds before skins, and where it opens.
- Whether hours in the AFK world show anywhere else (a head tag, a MOST AFK HOURS board).
