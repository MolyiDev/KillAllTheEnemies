---
paths:
  - "src/Lobby/**"
  - "tools/lobby/**"
  - "tools/afk/**"
  - "PlanBlackMarket.md"
  - "PlanAfk.md"
---

# The lobby, its world, and the AFK world

### The lobby

`LobbyService` owns the pads and sits each party member in a drop pod of the pad's bay (`PadsCore.PODS`), posed by their
place's clip (`PadsCore.POSES`), which the server plays; the party is picked on the **mission map**
(`MissionMapController`: the view is cut in the dark to a copy of the planet, never flown there; `LobbyController/Party` is the
screen over it); the bays are built into the place (`Workspace.Lobby.DropBays`, `tools/lobby/drop_bays.py`,
Maps.md 15) and `DropBayController` draws their pods and plays the launch
(`PadsCore.LAUNCH_SECONDS`, the pods falling through their hatches before the teleport). Architecture.md, The lobby,
has the rest (the sky: `SkyController`, never a second Sky, SunRays or Atmosphere; leaderboards and champions' crowns, the range's
dummies, the SHOP's theatre, the offer card, ORDERS, the free rewards).

- **Nothing teleports a player who has just joined before `LobbyTutorialService.WaitReadyAsync(player)`** (their client says
  its loading screen is drawn): one sent on while it still starts can freeze for good on a blank cover, and
  `playerPresence` alone lets that happen. A new teleport is `TeleportAsync` (`ReservedServerId`), never
  `TeleportToPrivateServer` (Architecture.md, "A new player's way in").
- **Abilities are cast in the lobby (its shooting range) by admins and developers alone** (the user, 2027-01-01: sixteen players' free ultimates froze everybody): `RangeAbilitiesService`'s
  `casterOf` refuses the rest and `RangeController/Abilities` draws them no cards. Passives, guns and worn pieces' tricks stay everybody's.
- **The lobby has no `Workspace.Arena`**, and `sightCast` with no params casts at the arena: a client that needs the
  lobby's floor or walls casts with params including `Workspace.Lobby` (`stepFx`, `WhipController`,
  `RangeCore.SightParams`).
- **After new pieces of the map: `tools/lobby/lighter.luau`** in the Lobby and the AFK place (Maps.md, "Studs in one layer"): a wall's studs are its own material, never six Textures over it.
- **Nobody leaves the plaza**: `Lobby.Map.Blockers` (`tools/lobby/blockers.luau`); after any change to its buildings `tools/lobby/escape.py lobby`, and
  again with `--climb`, both at 0 (Maps.md 16). The AFK world's are `walls()` in `tools/afk/layout.py`, put in by `tools/afk/blockers.py`; the check takes `afk`.
- **The black market** (`BlackMarketCore`, `BlackMarketService`, `BlackMarketController`, `LairCore`; Architecture.md,
  The black market): its stock is worked out from the clock on every side and never sent; the place holds the cave's
  rock (`tools/lobby/black_market.py`, Maps.md 17) and each client draws the Queen, her cocoons and the mist in the
  door at `LairCore`'s places, so the generator and `LairCore` change together. **A visit never waits on the
  server**: a body that walks into the mist is hers on its own client the frame it is out of sight (the server told
  after, `Enter`), the way out starts on the press (`Leave`), and a market weapon's slab calls the body in under her
  mist over the screen (`Visit`); she holds them while the screen is up (`BlackMarketController/Visit`; the server's
  `Grab` and `Let`), no prompt, and the camera hides every swap of the body for its copy.
- The lobby's screens are one up at a time: opening one over another goes through `LobbyController`'s `swapTo`, and a
  new screen joins `isPlayerScreenUp` and `closeScreens` (UI.md, "A screen's life").
- **Titles are worked out from the profile, never granted** (`TitlesCore.ProgressOf`: a new title is owned at once
  by whoever already met it), and **every title is drawn through `GlobalClient/UI/TitleText`** on a clock its owner
  writes only while it is seen. **`LobbyController`'s main chunk is at the 200-local limit**: a lobby piece that
  needs its state requires it (as `TitleToastController` does), never the other way.

### The AFK world (AFK place)

The lobby's code in a place of its own (`AfkCore.IsAfkWorld`) that pays Gems and XP each interval and moves an idle
player to another server before Roblox's 20-minute kick. Architecture.md, The AFK world.

- **The lobby's world:** `Workspace.Lobby.Map`, built in Studio and saved with the Lobby place; `tools/lobby/` reads,
  renders and rebuilds it offline (`preview.py dump` / `render`, the range's, the leaderboards room's and the show
  rooms' generators). Read `Maps.md` section 9 before changing anything there, and after any change run the audit
  on the Lobby and the AFK place (`tools/lobby/audit.py lobby|afk`, Maps.md 16: slits onto the planet, glows past
  their plates, lines short of their corners, arrows off their floors), and `tools/lobby/see_through.py` on a dump (slits in walls' corners and ceilings, which the audit cannot see); the user finds the rest by eye.
- **The Lobby and the AFK place stream with `Workspace.StreamingMinRadius` at 1024** (set in Studio, in no script or project file), so nothing of them is
  ever let go. At its default, 64, a phone short of memory threw `Workspace.Lobby.BlackMarket` out whole (5,613 instances, Atomic) and took it back, over
  and over: one 930 ms frame each time, in whatever the player was doing (`Replicator GC Job > Part/Model Removals`, performance/bench/LOOP.md).
