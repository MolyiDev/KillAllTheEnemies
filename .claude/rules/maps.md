---
paths:
  - "tools/maps/**"
  - "src/**/Map*"
  - "src/**/arenaMap*"
  - "Maps.md"
---

# Maps

- **Maps:** built in Studio, saved with the Game place under `ServerStorage.Maps` (a Model per `MapsCore.LIST` name),
  never mapped in Rojo; optional `Blockers` (invisible walls: never floor) and `Backdrop` (scenery moved out before the
  bake); no spawn parts. `Maps.md`; the rule that matters most: **no player may stand where enemies cannot follow**.
  **A new arena map, or a change to one, follows Maps.md section 18**: dressed in code (`tools/maps/dress/<Map>.luau`),
  `python3 tools/maps/check.py <sent.rbxl> <Map> <out>` passed and its pictures looked at before the user sees it, then
  `import.py` and `live.py` (walked, never teleported). The map stays calm: routes first, no prop nobody asked for.
  **A map under a roof** keeps its rock overhead in `Ceiling` (the bake skips it) and its light in
  `Game/Server/Utils/mapLight` (Maps.md 21). What falls out of the sky elsewhere **drills in through that roof and leaves down
  through the floor** (`Client/Utils/bore`, `boreFx`; VFX.md 121) **at places the map keeps, leaving real holes** (`places` in its `stall.json`, `tools/maps/places.luau` and `bores.luau`, `boreHoles`; VFX.md 122; put away 10 s after they close, once off the player's screen: 123): a new thing that comes from above asks `bore.RoofOver`, and
  an event that needs the sky says `NeedsSky`. One with no drill smashes straight down through the roof (`Client/Utils/roofBreak`: the totem, the potato; VFX.md 127). `ServerStorage.StudioMap` names the map a Studio playtest loads.
- **A model that is broken out of the map's floor or walls is drawn in their own material** (a MeshPart with no SurfaceAppearance, the part's `Material`, `MaterialVariant` and `Color`): painted studs beside real ones are
  seen at once (VFX.md 122).
- **A rest's pods land before the trader robot's stall on every map** (`places.Pods`: an arrangement for each size of squad, evenly about the stall's middle line: one pod is dead centre). The floor there is
  held all run and nothing of the map stands on it; a map with none lands them by each player. The upgrade pod under a roof has several places, one of the three nearest drawn at a time, never the last again.
- **No invisible wall over a rock a player could step or hop onto** (Maps.md 21): the crowd's floor when it is wide and a step up, a `Ledge` when a blow reaches across it, else lowered to a step or raised past a jump in the dress. **Not by a wall**: a rock there is part of the wall (half the sides to be hit from, easier than any floor). Read the build's `WALLED LOW` lines.
