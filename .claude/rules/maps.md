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
