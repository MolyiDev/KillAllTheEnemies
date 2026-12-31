---
paths:
  - "Assets/**"
  - "tools/ree/**"
  - "tools/reference/**"
  - "tools/unity/**"
  - "tools/uimatt/**"
  - "VFX.md"
---

# Seeing effects, models and UI offline (ror, ree, rur), and reading references

- **Seeing effects and UI offline:** `ror` (model or effect to PNGs and MP4), `ree` (Luau against an emulated engine)
  and `rur-native` (Roblox UI), in `~/.local/bin`, docs in `~/.local/share/roblox-tools/`; workflow VFX.md section 25.
  - Point `ROR_ROBLOX_CONTENT` (ror, ree) **and** `RUR_ROBLOX_CONTENT` (rur) at Vinegar's Studio `content` folder, or
    built-in fonts and textures (and a rur ViewportFrame) silently draw nothing. Group-owned images 403: swap ids for
    local PNGs or set `ROBLOX_ASSET_DELIVERY_API_KEY`. Never hand them a `.ROBLOSECURITY` cookie or
    `ROR_STUDIO_COOKIE=1`.
  - Whole flat faces glowing white on a mesh from Roblox are ror's (faces of one colour have no tangent), not the model's (Models.md 141).
  - ror does not draw `ResampleMode = Pixelated` (judge pixel art in Blender and Studio); it draws a MeshPart at `Size /
    InitialSize` of its bounds (set both in lune); it draws a SurfaceAppearance's maps from `file://` paths and its
    `Color`: film a model whose glow or tint matters with them (`Assets/effects/boulder/local_rock.luau`), never a bare
    `TextureID` copy. A round not yet uploaded is drawn from its `.obj` files (`Assets/effects/tyrant/obj_mesh.py`). A
    kit's burst templates are `Enabled = false`; a film's `print`s are in its `record/events.json`.
  - **The place is `LightingStyle` Soft and ror's default is Realistic**: a script cannot set it (a `pcall` round it does nothing), so hand ror the
    place's own Lighting (`--lighting-from`) whenever local lights matter. Under Soft a lamp has no shadow and no angle: it lights every side of all
    within its Range, through walls. The Queen's films were lit Realistic and burnt white in Studio (`Assets/cinematics/soften`
    turns such lamps, by rays, for both bosses' scenes; `queen_story/game/soft.py`'s `measure` lays the brightness of two films side by side).
    Hand ror a Lighting with no effects in it when the stage makes its own: ror goes on drawing the file's, and the dusk came out twice as yellow.
  - **A film's BEFORE is frozen the day the new one goes in** (`git show HEAD:<file>`, kept beside the film): taken from `src`
    it is the new code, and looks right (VFX.md 25).
  - **A body that travels is filmed with the camera carried with it** (`--camera-track` keys from a first film:
    `Assets/effects/gargoyle/preview_flight.sh follow`). **A drawn reach is filmed from straight above with the dealt
    reach drawn on, counting lit pixels along the axes** (VFX.md 62: a template's own numbers were off by a third).

- **A new move is shown to yourself as a rough first** (small, a few seconds, and once with the body alone: no hands, no effects), then filmed whole. A final is looked at as a sheet at 8 to 15 frames a second round
  the beat that changed, and its loudness laid beside the old film's each half second. A film on a page the user judges is changed WITH its page (`attacks/kit/swap.py`, `page.py`, `test_page.mjs`): what is not ready is
  taken off it, never left there old.
- **Two clips meet in the game's blend, not in the clips**: before a motion is made again, measure how long the way INTO it lasts (Animations.md 88).

- **"Like X" starts with a picture of X**: render or grab the reference in the same state (at rest, at the blow) and lay ours beside it at the same size before the first showing. Numbers read from its code and then "adjusted" were wrong
  four times over (a sword's idle; Viewmodel.md 29). **A film's arms, hands and holds are drawn by the game's own code** (lifted out of `src`), never by a copy written for the film.
- **References:** `python3 tools/clipshake.py <clip> <start s> <seconds> [crop]` prints a reference clip's camera
  shake (measure it before tuning ours); `python3 -I tools/unity/psdump.py <Assets> <prefab or folder>` prints a Unity
  game's particle systems (`../Guns N Goblins`); ideas taken from one are filmed before and after first (VFX.md 50).
